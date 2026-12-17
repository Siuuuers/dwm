extends Button
class_name ShopItemBox

signal inspection_requested

const SHOP_THEME := preload("res://scripts/ui/shop/ShopTheme.gd")

var _scene_presentation := false
var selected := false:
	set(value):
		if selected == value: return
		selected = value
		queue_redraw()
var item_id := ""
var name_label: Label
var price_label: Label
var availability_label: Label
var _art: Texture2D
var _art_rect := Rect2(8, 8, 56, 56)
var _available := false
var _copy: Array[String] = []
var _pointer: Control
var _held := false
var _hover := false
var _roles: Dictionary = {}
var _catalog_layout_pending := false

func _apply_roles(roles: Dictionary, scene: bool) -> void:
	if _scene_presentation and not scene: return
	var ink_changed: bool = _roles.get("primary_ink") != roles.primary_ink
	_scene_presentation = scene
	_roles = roles
	if ink_changed and is_instance_valid(name_label):
		for label: Label in [name_label, price_label, availability_label]:
			label.add_theme_color_override("font_color", _roles.primary_ink)
	queue_redraw()

func configure(record: Dictionary, price_copy: String, availability_copy: String, catalog_layout_pending: bool = false) -> void:
	cancel_contact()
	item_id = record.id
	_art = record.card_art
	_available = record.available
	_copy.assign([record.name, price_copy, availability_copy])
	accessibility_name = ", ".join(_copy)
	_catalog_layout_pending = catalog_layout_pending
	if is_node_ready() and not _catalog_layout_pending:
		show()
		focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
		refresh_layout()
		refresh_layout.call_deferred()

func _ready() -> void:
	if _roles.is_empty(): _roles = SHOP_THEME.resolve(&"after_hours")
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	clip_text = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for index in 3:
		var label := Label.new()
		label.name = ["NameLabel", "PriceLabel", "AvailabilityLabel"][index]
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.clip_text = true
		label.add_theme_constant_override("line_spacing", 0)
		label.add_theme_color_override("font_color", _roles.primary_ink)
		add_child(label)
	name_label = get_node("NameLabel")
	price_label = get_node("PriceLabel")
	availability_label = get_node("AvailabilityLabel")
	_pointer = Control.new()
	_pointer.name = "PointerSurface"
	_pointer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pointer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pointer.gui_input.connect(_pointer_input)
	_pointer.mouse_entered.connect(_pointer_entered)
	_pointer.mouse_exited.connect(cancel_contact)
	add_child(_pointer)
	focus_entered.connect(func(): inspection_requested.emit())
	for event: Signal in [focus_entered, focus_exited, button_down, button_up]:
		event.connect(queue_redraw)
	visibility_changed.connect(cancel_contact)
	theme_changed.connect(_refresh_unless_pending, CONNECT_DEFERRED)
	_refresh_unless_pending()
	if _copy.is_empty():
		focus_mode = Control.FOCUS_NONE
		hide()

func _refresh_unless_pending() -> void:
	if not _catalog_layout_pending: refresh_layout()

func refresh_layout() -> void:
	_catalog_layout_pending = false
	if not is_instance_valid(name_label): return
	var host_font_size := get_theme_font_size("font_size")
	var card_font_size := 24 if host_font_size >= 30 else (20 if host_font_size >= 25 else 16)
	var font := get_theme_font("font")
	var line_height := ceilf(font.get_height(card_font_size))
	var bottom := 8.0
	var labels := [name_label, price_label, availability_label]
	for index in labels.size():
		var label: Label = labels[index]
		var left := 72.0 if index == 0 else 8.0
		var width := size.x - left - (16.0 if index == 2 else 8.0)
		if not label.has_theme_font_size_override("font_size") or label.get_theme_font_size("font_size") != card_font_size:
			label.add_theme_font_size_override("font_size", card_font_size)
		label.text = _copy[index] if _copy.size() == 3 else ""
		var measured := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT,
			width, card_font_size, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
		var height := maxf(line_height * (2 if index == 0 else 1), ceilf(measured.y))
		if index == 1: bottom = maxf(bottom, _art_rect.end.y) + 4
		if index == 2: bottom += 2
		label.position = Vector2(left, bottom)
		label.size = Vector2(width, height)
		bottom += height
	var card_height := maxf(176, ceilf((bottom + 8) / 2.0) * 2.0)
	custom_minimum_size = Vector2(144, card_height)
	queue_redraw()

func cancel_contact() -> void:
	if not (_held or _hover or has_focus() or is_pressed()): return
	_held = false
	_hover = false
	var was_disabled := disabled
	disabled = true
	disabled = was_disabled
	queue_redraw()

func set_admitted(admitted: bool) -> void:
	cancel_contact()
	disabled = not admitted
	focus_mode = Control.FOCUS_ALL if admitted else Control.FOCUS_NONE

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT: cancel_contact()

func _pointer_entered() -> void:
	if disabled or not is_visible_in_tree() or Input.get_mouse_button_mask() != 0: return
	inspection_requested.emit()
	_hover = true
	queue_redraw()

func _pointer_input(event: InputEvent) -> void:
	if disabled or not is_visible_in_tree():
		cancel_contact()
		return
	if event is InputEventMouseMotion:
		var inside := Rect2(Vector2.ZERO, size).has_point(event.position)
		if inside and event.button_mask == 0: inspection_requested.emit()
		_hover = inside
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer.accept_event()
		_hover = Rect2(Vector2.ZERO, size).has_point(event.position)
		if event.pressed:
			_held = not event.double_click
		else:
			var activate := _held and _hover and not event.is_canceled()
			_held = false
			if activate:
				grab_focus()
				pressed.emit()
	queue_redraw()

func _draw() -> void:
	if _copy.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO, size), _roles.selected_plane if selected else _roles.controlled_face)
	draw_rect(Rect2(4, 4, size.x - 8, size.y - 8), _roles.laminate)
	if _art != null:
		var aperture := _art_rect.grow(2)
		draw_rect(aperture, _roles.paper)
		draw_rect(aperture, _roles.structure, false, 2)
		draw_texture_rect(_art, _art_rect, false)
	draw_rect(Rect2(8, size.y - 8, size.x - 16, 2), _roles.structure)
	if not _available: draw_rect(Rect2(size.x - 10, size.y - 16, 2, 10), _roles.structure)
	if selected: draw_rect(Rect2(0, size.y - 4, size.x, 4), _roles.selected_ink)
	if _held or is_pressed(): draw_rect(Rect2(size.x - 6, 4, 2, size.y - 8), _roles.structure)
	elif _hover: draw_rect(Rect2(4, 4, 2, size.y - 8), _roles.structure)
	if has_focus():
		draw_rect(Rect2(-7, -7, size.x + 14, size.y + 14), _roles.dark_focus_outer, false, 2)
		draw_rect(Rect2(-3, -3, size.x + 6, size.y + 6), _roles.dark_focus_inner, false, 2)
