extends Control
signal close_requested
enum { TEXT, CONTENT_LOCALE, SECONDARY_TEXT, SECONDARY_LOCALE }
const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")

class HistoryClose extends Button:
	var admitted: Callable
	var generation := 0
	func _notification(what: int) -> void:
		if what != NOTIFICATION_ACCESSIBILITY_UPDATE: return
		var element := get_accessibility_element()
		if element.is_valid():
			DisplayServer.accessibility_update_add_action(element, DisplayServer.ACTION_CLICK, _activate.bind(generation))
	func _activate(_request: Variant, captured_generation: int) -> void:
		if captured_generation == generation and admitted.is_valid() and admitted.call() == true:
			pressed.emit()

class ReadingScroll extends ScrollContainer:
	var admitted: Callable
	var generation := 0
	func _notification(what: int) -> void:
		if what != NOTIFICATION_ACCESSIBILITY_UPDATE: return
		var element := get_accessibility_element()
		if not element.is_valid(): return
		DisplayServer.accessibility_update_set_role(element, DisplayServer.ROLE_SCROLL_VIEW)
		DisplayServer.accessibility_update_set_scroll_y(element, scroll_vertical)
		var bar := get_v_scroll_bar()
		DisplayServer.accessibility_update_set_scroll_y_range(element, 0, maxf(0, bar.max_value - bar.page))
		for pair: Array in [[DisplayServer.ACTION_SCROLL_UP, -1], [DisplayServer.ACTION_SCROLL_DOWN, 1]]:
			DisplayServer.accessibility_update_add_action(element, pair[0], _accessibility_scroll.bind(pair[1], generation))
		for pair: Array in [[DisplayServer.ACTION_SCROLL_BACKWARD, -1], [DisplayServer.ACTION_SCROLL_FORWARD, 1]]:
			DisplayServer.accessibility_update_add_action(element, pair[0], _accessibility_page.bind(pair[1], generation))
		DisplayServer.accessibility_update_add_action(element, DisplayServer.ACTION_SET_SCROLL_OFFSET, _accessibility_offset.bind(generation))
	func _accessibility_scroll(unit: Variant, direction: int, captured_generation: int) -> void:
		if captured_generation == generation and admitted.is_valid() and admitted.call() == true:
			scroll_vertical += direction * int(size.y if unit == DisplayServer.SCROLL_UNIT_PAGE else 64)
	func _accessibility_page(_request: Variant, direction: int, captured_generation: int) -> void:
		if captured_generation == generation and admitted.is_valid() and admitted.call() == true:
			scroll_vertical += direction * int(size.y)
	func _accessibility_offset(value: Variant, captured_generation: int) -> void:
		if value is Vector2 and captured_generation == generation and admitted.is_valid() and admitted.call() == true:
			scroll_vertical = int(value.y)

var reading_scroll: ReadingScroll
var close_button: HistoryClose
var _heading: Label
var _rows: VBoxContainer
var _mounted_rows: Array[Array] = []
var _mounted_style: Array = []
var _separator_style := _plate(Color.TRANSPARENT, Color.TRANSPARENT)
var _admission: Callable
var _active := false
var _interactive := false
var _foreground := true
var _close_touch: Dictionary = {}
var _touch_id := -1
var _back_contact := ""
var _blocked_through := 0
var _input_owner: Node
var _roles: Dictionary = {}
var _text_percent := 100
var _font_style := "pixel"

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()

func _ready() -> void:
	_heading = Label.new()
	_heading.name = "Heading"
	_heading.position = Vector2(32, 16)
	_heading.size = Vector2(928, 64)
	_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_heading)
	close_button = HistoryClose.new()
	close_button.admitted = _is_admitted
	close_button.name = "Close"
	close_button.position = Vector2(992, 16)
	close_button.size = Vector2(272, 64)
	close_button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	close_button.pressed.connect(_request_close)
	add_child(close_button)
	reading_scroll = ReadingScroll.new()
	reading_scroll.name = "ReadingScroll"
	reading_scroll.position = Vector2(16, 96)
	reading_scroll.size = Vector2(1248, 608)
	reading_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	reading_scroll.focus_mode = Control.FOCUS_ALL
	reading_scroll.admitted = _is_admitted
	reading_scroll.gui_input.connect(_scroll_input)
	reading_scroll.draw.connect(_draw_focus.bind(reading_scroll))
	add_child(reading_scroll)
	_rows = VBoxContainer.new()
	_rows.name = "Captions"
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_theme_constant_override(&"separation", 16)
	reading_scroll.add_child(_rows)
	_rows.sort_children.connect(reading_scroll.queue_sort)
	reading_scroll.get_v_scroll_bar().focus_mode = Control.FOCUS_NONE
	reading_scroll.get_v_scroll_bar().theme_type_variation = &"WitnessedHistoryScrollBar"
	for control: Control in [reading_scroll, close_button]:
		control.focus_entered.connect(control.queue_redraw)
		control.focus_exited.connect(control.queue_redraw)
		var other: Control = close_button if control == reading_scroll else reading_scroll
		control.focus_next = control.get_path_to(other)
		control.focus_previous = control.get_path_to(other)
		control.focus_neighbor_left = control.get_path_to(other)
		control.focus_neighbor_right = control.get_path_to(other)
		control.focus_neighbor_top = control.get_path_to(other)
		control.focus_neighbor_bottom = control.get_path_to(other)
	close_button.draw.connect(_draw_focus.bind(close_button))

func configure(presentation: Theme, localization: Object, input_owner: Node, admission: Callable) -> bool:
	if not is_node_ready() or presentation == null or not admission.is_valid() \
			or not is_instance_valid(localization) or not is_instance_valid(input_owner): return false
	for method: String in ["has_key", "t", "get_locale"]:
		if not localization.has_method(method): return false
	for method: String in ["get_contact_generation", "has_held_contact_through", "get_held_contact_count", "get_physical_contact_id", "observe_physical_contact"]:
		if not input_owner.has_method(method): return false
	for key: String in ["witnessed.transport.history", "button.close"]:
		if localization.call("has_key", key) != true: return false
	var roles := {}
	for role: StringName in [&"field", &"deep", &"current", &"text", &"rule", &"focus_outer", &"focus_inner"]:
		if not presentation.has_color(role, &"WitnessedCaption"): return false
		roles[role] = presentation.get_color(role, &"WitnessedCaption")
		var color: Color = roles[role]
		if color.a != 1.0: return false
	var palette_changed := roles != _roles
	_roles = roles
	_input_owner = input_owner
	_admission = admission
	if theme != presentation: theme = presentation
	if localization.has_method("get_presentation_profile"):
		var preferences: Dictionary = localization.get_presentation_profile()
		_text_percent = int(preferences.get("text_size", 100))
		_font_style = str(preferences.get("font_style", "pixel"))
	_heading.text = String(localization.t("witnessed.transport.history"))
	close_button.text = String(localization.t("button.close"))
	var locale := String(localization.call("get_locale")).replace("_", "-")
	_heading.language = locale
	close_button.language = locale
	reading_scroll.accessibility_name = _heading.text
	reading_scroll.accessibility_description = ""
	if _active: set_interactive(_interactive)
	if not palette_changed: return true
	_separator_style.bg_color = _roles[&"rule"]
	_heading.add_theme_color_override(&"font_color", _roles[&"text"])
	for row: Node in _rows.get_children():
		if row is RichTextLabel:
			row.add_theme_color_override(&"default_color", _roles[&"text"])
	var plane := _plate(_roles[&"current"], Color.TRANSPARENT)
	plane.set_content_margin_all(16)
	reading_scroll.add_theme_stylebox_override(&"panel", plane)
	var close_plate := _plate(_roles[&"field"], _roles[&"rule"])
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		close_button.add_theme_stylebox_override(state, close_plate)
	close_button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_disabled_color"]:
		close_button.add_theme_color_override(state, _roles[&"text"])
	queue_redraw()
	return true

func present(captions: Array) -> bool:
	if _roles.is_empty() or not _admission.is_valid() or _admission.call() != true or captions.is_empty(): return false
	var rows: Array[Array] = []
	for caption: Variant in captions:
		if caption is String:
			if caption.strip_edges().is_empty(): return false
			rows.append([caption, close_button.language, "", ""])
		elif caption is Dictionary and caption.has("text"):
			rows.append([caption.text, caption.get("content_locale", close_button.language),
				caption.get("secondary_text", ""), caption.get("secondary_locale", "")])
		else: return false
	var style := [_text_percent, _font_style]
	if rows != _mounted_rows or style != _mounted_style:
		_refresh_rows(rows, style == _mounted_style)
		_mounted_rows = rows
		_mounted_style = style
	_active = true
	set_interactive(true)
	reading_scroll.scroll_vertical = 0
	show()
	reading_scroll.grab_focus()
	queue_accessibility_update()
	return true

func _refresh_rows(rows: Array[Array], same_style: bool) -> void:
	var retained := 0
	var controls := 0
	for index in mini(rows.size(), _mounted_rows.size()):
		var row := rows[index]
		var prior := _mounted_rows[index]
		var bilingual := not str(row[SECONDARY_TEXT]).is_empty()
		var was_bilingual := not str(prior[SECONDARY_TEXT]).is_empty()
		if row[TEXT] != prior[TEXT] and row[CONTENT_LOCALE] == prior[CONTENT_LOCALE]: break
		if index > 0: controls += 1
		if not same_style or row != prior:
			_update_caption(_rows.get_child(controls), row, prior, TEXT, same_style)
			if bilingual and was_bilingual:
				_update_caption(_rows.get_child(controls + 1), row, prior, SECONDARY_TEXT, same_style)
			elif bilingual:
				_add_caption(str(row[SECONDARY_TEXT]), str(row[SECONDARY_LOCALE]), "Secondary%d" % index,
					_rows.get_child(controls))
			elif was_bilingual:
				_remove_control(controls + 1)
		controls += 2 if bilingual else 1
		retained += 1
	while _rows.get_child_count() > controls:
		_remove_control(-1)
	for index: int in range(retained, rows.size()):
		var row: Array = rows[index]
		if index > 0:
			var separator := HSeparator.new()
			separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
			separator.add_theme_stylebox_override(&"separator", _separator_style)
			separator.custom_minimum_size.y = 2
			_rows.add_child(separator)
		_add_caption(str(row[TEXT]), str(row[CONTENT_LOCALE]), "Caption%d" % index)
		if not str(row[SECONDARY_TEXT]).is_empty():
			_add_caption(str(row[SECONDARY_TEXT]), str(row[SECONDARY_LOCALE]), "Secondary%d" % index)

func _update_caption(label: RichTextLabel, row: Array, prior: Array, field: int, same_style: bool) -> void:
	var locale := CONTENT_LOCALE if field == TEXT else SECONDARY_LOCALE
	if not same_style or row[locale] != prior[locale]:
		label.language = str(row[locale]).replace("_", "-")
		_apply_font(label)
	if row[field] != prior[field]:
		_set_caption_text(label, str(row[field]))

func _remove_control(index: int) -> void:
	var child := _rows.get_child(index)
	_rows.remove_child(child)
	child.queue_free()

func _add_caption(text: String, locale: String, node_name: String, after: Node = null) -> void:
	var label := RichTextLabel.new()
	label.name = node_name
	label.bbcode_enabled = true
	label.selection_enabled = false
	label.focus_mode = Control.FOCUS_NONE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.fit_content = true
	label.scroll_active = false
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_stylebox_override(&"normal", StyleBoxEmpty.new())
	label.add_theme_color_override(&"default_color", _roles[&"text"])
	label.add_theme_color_override(&"font_outline_color", Color.TRANSPARENT)
	label.add_theme_constant_override(&"outline_size", 0)
	label.language = locale.replace("_", "-")
	_apply_font(label)
	if after == null: _rows.add_child(label)
	else: after.add_sibling(label)
	_set_caption_text(label, text)

func _set_caption_text(label: RichTextLabel, text: String) -> void:
	label.text = preload("res://scripts/localization/StoryLocalization.gd").display_markup(text)

func _apply_font(label: RichTextLabel) -> void:
	label.begin_bulk_theme_override()
	var font := TYPOGRAPHY.story_font(label.language, _text_percent, _font_style)
	for role: StringName in [&"normal_font", &"bold_font", &"italics_font", &"bold_italics_font", &"mono_font"]:
		label.add_theme_font_override(role, font)
	label.end_bulk_theme_override()

func set_interactive(enabled: bool) -> void:
	_interactive = enabled
	_back_contact = ""
	_touch_id = -1
	_close_touch.clear()
	_blocked_through = _input_owner.get_contact_generation() if is_instance_valid(_input_owner) and _input_owner.get_held_contact_count() > 0 else 0
	if is_instance_valid(close_button):
		close_button.disabled = not enabled
		close_button.set_pressed_no_signal(false)
		close_button.generation += 1
		close_button.queue_accessibility_update()
	if is_instance_valid(reading_scroll):
		reading_scroll.generation += 1
		reading_scroll.queue_accessibility_update()

func dismiss() -> void:
	_active = false
	set_interactive(false)
	hide()
	queue_accessibility_update()

func get_captions() -> Array[String]:
	var captions: Array[String] = []
	if _active:
		for row: Array in _mounted_rows:
			captions.append(row[TEXT])
	captions.make_read_only()
	return captions

func _is_admitted() -> bool:
	return _active and _interactive and _foreground and _blocked_through == 0 and is_visible_in_tree() and _admission.is_valid() and _admission.call() == true

func _request_close() -> void:
	if _is_admitted(): close_requested.emit()

func _input(event: InputEvent) -> void:
	if not _active or not is_visible_in_tree(): return
	_input_owner.observe_physical_contact(event)
	if _blocked_through > 0:
		if _input_owner.has_held_contact_through(_blocked_through):
			get_viewport().set_input_as_handled()
			return
		_blocked_through = 0
	if not _is_admitted():
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()
		return
	if _input_owner.get_held_contact_count() > 1:
		_back_contact = ""
		_close_touch.clear()
		close_button.set_pressed_no_signal(false)
	if event is InputEventScreenTouch:
		var local: Vector2 = close_button.get_global_transform_with_canvas().affine_inverse() * event.position
		var inside := Rect2(Vector2.ZERO, close_button.size).has_point(local)
		if event.pressed and inside:
			if _input_owner.get_held_contact_count() == 1 and not event.canceled and not event.double_tap:
				_close_touch = {"index": event.index, "position": event.position, "started": Time.get_ticks_msec()}
				close_button.set_pressed_no_signal(true)
			get_viewport().set_input_as_handled()
			return
		if not event.pressed and _close_touch.get("index", -1) == event.index:
			var activate: bool = inside and not event.canceled and event.position.distance_to(_close_touch.position) <= 8.0 \
				and Time.get_ticks_msec() - int(_close_touch.started) < 500
			_close_touch.clear()
			close_button.set_pressed_no_signal(false)
			get_viewport().set_input_as_handled()
			if activate: _request_close()
			return
	elif event is InputEventScreenDrag and _close_touch.get("index", -1) == event.index:
		if event.position.distance_to(_close_touch.position) > 8.0:
			_close_touch.clear()
			close_button.set_pressed_no_signal(false)
		get_viewport().set_input_as_handled()
		return
	if event.is_action(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		var id: String = _input_owner.get_physical_contact_id(event)
		if event.is_pressed():
			if not event.is_echo() and not id.is_empty(): _back_contact = id
		elif not id.is_empty() and id == _back_contact:
			_back_contact = ""
			_request_close()
		return
	var direction := 0
	if event.is_action(&"ui_page_up"): direction = -1
	elif event.is_action(&"ui_page_down"): direction = 1
	elif event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER: direction = -1
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER: direction = 1
	if direction != 0:
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo(): reading_scroll.scroll_vertical += direction * int(reading_scroll.size.y)
	elif event.is_action(&"ui_up") or event.is_action(&"ui_down"):
		if reading_scroll.has_focus():
			get_viewport().set_input_as_handled()
			if event.is_pressed(): reading_scroll.scroll_vertical += -64 if event.is_action(&"ui_up") else 64
	elif event is InputEventScreenDrag and event.index == _touch_id:
		reading_scroll.scroll_vertical -= int(event.relative.y)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and not event.pressed and event.index == _touch_id:
		_touch_id = -1
		get_viewport().set_input_as_handled()

func _scroll_input(event: InputEvent) -> void:
	if not _is_admitted(): return
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		_touch_id = event.index
		reading_scroll.accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if _active and is_visible_in_tree() and (event is InputEventKey or event is InputEventAction or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()

func _draw() -> void:
	if _roles.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO, size), _roles[&"field"])
	draw_rect(Rect2(0, 0, 1280, 80), _roles[&"deep"])
	draw_rect(Rect2(0, 80, 1280, 2), _roles[&"rule"])

func _draw_focus(control: Control) -> void:
	if not control.has_focus() or _roles.is_empty(): return
	control.draw_rect(Rect2(Vector2(3, 3), control.size - Vector2(6, 6)), _roles[&"focus_outer"], false, 2)
	control.draw_rect(Rect2(Vector2(7, 7), control.size - Vector2(14, 14)), _roles[&"focus_inner"], false, 2)

func _plate(fill: Color, edge: Color) -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = fill
	plate.border_color = edge
	plate.set_border_width_all(2 if edge.a > 0 else 0)
	return plate

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_foreground = false
		set_interactive(_interactive)
	elif what in [NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_IN]:
		_foreground = true
		set_interactive(_interactive)
	if what != NOTIFICATION_ACCESSIBILITY_UPDATE: return
	var element := get_accessibility_element()
	if element.is_valid():
		DisplayServer.accessibility_update_set_role(element, DisplayServer.ROLE_DIALOG)
		DisplayServer.accessibility_update_set_flag(element, DisplayServer.FLAG_MODAL, true)
