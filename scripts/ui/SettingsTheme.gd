class_name SettingsTheme
extends RefCounted

const _BUTTON_STATES := [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]
const _BUTTON_COLORS := [&"font_color", &"font_hover_color", &"font_pressed_color",
	&"font_hover_pressed_color", &"font_focus_color", &"font_disabled_color"]
const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
const PALETTES := preload("res://scripts/settings/SettingsPaletteRegistry.gd")
const ROLES := PALETTES.TUPLES["after_hours/standard/standard"]
const SAMPLE_COPY := {
	"ja": ["選択中","フォーカス","警告","利用不可"],
	"ko": ["선택됨","포커스","경고","사용 불가"],
	"en": ["Selected", "Focus", "Warning", "Unavailable"],
	"zh-CN": ["已选择", "焦点", "警告", "不可用"],
	"zh-HK": ["已選擇", "焦點", "警告", "無法使用"],
}


static func build(locale: String, percent: int, palette_id: StringName = &"after_hours", high_contrast: bool = false, colour_preset: String = "standard", day: int = 1, font_style: String = "pixel") -> Theme:
	return _build_context(locale, percent, palette_id, high_contrast, colour_preset, day, font_style, false)

static func build_scene(locale: String, percent: int, palette_id: StringName = &"after_hours", high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel") -> Theme:
	return _build_context(locale, percent, palette_id, high_contrast, colour_preset, null, font_style, true)

static func _build_context(locale: String, percent: int, palette_id: StringName = &"after_hours", high_contrast: bool = false, colour_preset: String = "standard", day: Variant = 1, font_style: String = "pixel", scene: bool = false) -> Theme:
	var roles: Dictionary = PALETTES.resolve(palette_id, high_contrast, colour_preset)
	if roles.is_empty() or (not scene and (day < 1 or day > 7)):
		return null
	var selected := TYPOGRAPHY.multilingual_font(locale, percent, font_style)
	if selected == null: return null
	var result := Theme.new()
	result.set_block_signals(true)
	result.default_font = selected
	result.default_font_size = TYPOGRAPHY.font_size(locale, percent, 24, font_style)
	for role: String in roles:
		result.set_color(role, &"Settings", roles[role])
	result.set_color("font_color", &"Label", roles.paper_ink)
	var button_face := box(roles.paper, roles.paper_ink, 2)
	var empty := StyleBoxEmpty.new()
	const BUTTON_TYPES := [&"Button", &"CheckBox", &"OptionButton"]
	var ink: Color = roles.paper_ink
	for type: StringName in BUTTON_TYPES:
		for state: StringName in _BUTTON_STATES:
			result.set_stylebox(state, type, button_face)
		for state: StringName in _BUTTON_COLORS:
			result.set_color(state, type, ink)
		result.set_stylebox("focus", type, empty)
		result.set_color("icon_normal_color", type, ink)
		result.set_color("icon_disabled_color", type, ink)
	result.set_type_variation(&"SettingsBinding", &"Button")
	for state: StringName in _BUTTON_COLORS:
		result.set_color(state, &"SettingsBinding", Color.TRANSPARENT)
	result.set_constant("h_separation", &"CheckBox", 12)
	for state: String in ["checked", "unchecked"]:
		var icon := check_icon(state == "checked", roles)
		result.set_icon(state, &"CheckBox", icon)
		result.set_icon(state + "_disabled", &"CheckBox", icon)
	result.set_icon("arrow", &"OptionButton", arrow_icon(roles))
	result.set_constant("arrow_margin", &"OptionButton", 12)
	result.set_constant("modulate_arrow", &"OptionButton", 0)
	result.set_stylebox("panel", &"PopupMenu", box(roles.paper, roles.paper_ink, 2))
	result.set_stylebox("hover", &"PopupMenu", box(roles.filed))
	for state: String in ["font_color", "font_hover_color", "font_disabled_color"]:
		result.set_color(state, &"PopupMenu", roles.paper_ink)
	result.set_constant("v_separation", &"PopupMenu", 16)
	for state: String in ["slider", "grabber_area", "grabber_area_highlight"]:
		result.set_stylebox(state, &"HSlider", empty)
	var transparent := Image.create(24, 32, false, Image.FORMAT_RGBA8)
	transparent.fill(Color.TRANSPARENT)
	var grabber := ImageTexture.create_from_image(transparent)
	for state: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		result.set_icon(state, &"HSlider", grabber)
	result.set_stylebox("focus", &"HSlider", empty)
	result.set_block_signals(false)
	return result


static func color_from_theme(source: Theme, role: StringName) -> Color:
	return source.get_color(role, &"Settings") if source != null and source.has_color(role, &"Settings") else ROLES[role]


static func color_for(control: Control, role: StringName) -> Color:
	return control.get_theme_color(role, &"Settings") if control.has_theme_color(role, &"Settings") else ROLES[role]


static func box(fill: Color, edge: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


static func confirmation_theme(source: Theme, font_size: int, large_targets: bool) -> Theme:
	var paper_color := color_from_theme(source, &"paper")
	var paper_ink_color := color_from_theme(source, &"paper_ink")
	var ink_color := color_from_theme(source, &"ink")
	var result := Theme.new()
	result.set_block_signals(true)
	result.default_font = source.default_font
	result.default_font_size = font_size
	var panel := box(paper_color, paper_ink_color, 2)
	panel.content_margin_left = 24
	panel.content_margin_right = 24
	panel.content_margin_top = 24
	panel.content_margin_bottom = 24
	result.set_stylebox("panel", &"AcceptDialog", panel)
	result.set_constant("buttons_separation", &"AcceptDialog", 32)
	result.set_constant("buttons_min_height", &"AcceptDialog", maxi(64 if large_targets else 48, font_size * 2))
	result.set_constant("buttons_min_width", &"AcceptDialog", 96)
	result.set_constant("separation", &"HBoxContainer", 24)
	var button_face := box(color_from_theme(source, &"face"))
	for state: StringName in _BUTTON_STATES:
		result.set_stylebox(state, &"Button", button_face)
	for state: StringName in _BUTTON_COLORS:
		result.set_color(state, &"Button", ink_color)
	var border := box(paper_color, paper_ink_color, 2)
	border.expand_margin_left = 2
	border.expand_margin_right = 2
	border.expand_margin_top = font_size + 24
	border.expand_margin_bottom = 2
	result.set_stylebox("embedded_border", &"Window", border)
	result.set_stylebox("embedded_unfocused_border", &"Window", border)
	result.set_font("title_font", &"Window", result.default_font)
	result.set_font_size("title_font_size", &"Window", font_size)
	result.set_constant("title_height", &"Window", font_size + 24)
	result.set_color("title_color", &"Window", paper_ink_color)
	result.set_constant("close_h_offset", &"Window", 24)
	result.set_constant("close_v_offset", &"Window", (font_size + 24) / 2 + 8)
	var close_image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	close_image.fill(Color.TRANSPARENT)
	for point: int in range(3, 13):
		close_image.fill_rect(Rect2i(point, point, 2, 2), paper_ink_color)
		close_image.fill_rect(Rect2i(15 - point, point, 2, 2), paper_ink_color)
	var close_icon := ImageTexture.create_from_image(close_image)
	for icon: String in ["close", "close_pressed"]:
		result.set_icon(icon, &"Window", close_icon)
	result.set_block_signals(false)
	return result


static func apply_scroll(scroll: ScrollContainer, paper: bool) -> void:
	var fill: Color = color_for(scroll, &"paper" if paper else &"face")
	var edge: Color = color_for(scroll, &"paper_ink" if paper else &"structure")
	var panel := box(fill)
	panel.content_margin_left = 16 if paper else 8
	panel.content_margin_right = 16 if paper else 8
	scroll.add_theme_stylebox_override("panel", panel)
	var bar := scroll.get_v_scroll_bar()
	var track := box(fill, edge, 2)
	track.content_margin_left = 6
	track.content_margin_right = 6
	bar.begin_bulk_theme_override()
	bar.add_theme_stylebox_override("scroll", track)
	var thumb := box(color_for(scroll, &"paper_focus" if paper else &"ink"))
	thumb.content_margin_left = 6
	thumb.content_margin_right = 6
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, thumb)
	var blank := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for icon: String in ["increment", "increment_highlight", "increment_pressed", "decrement", "decrement_highlight", "decrement_pressed"]:
		bar.add_theme_icon_override(icon, blank)
	bar.end_bulk_theme_override()


static func apply_category(button: Button, selected: bool) -> void:
	var face := box(color_for(button, &"face"))
	var filed := box(color_for(button, &"filed"))
	var ink_color := color_for(button, &"ink")
	var paper_ink_color := color_for(button, &"paper_ink")
	button.begin_bulk_theme_override()
	for state: String in ["normal", "hover", "disabled"]:
		button.add_theme_stylebox_override(state, face)
	for state: String in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, filed)
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, ink_color)
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, paper_ink_color)
	button.end_bulk_theme_override()
	apply_category_selection(button, selected)


static func apply_category_selection(button: Button, selected: bool) -> void:
	var ink := color_for(button, &"paper_ink" if selected else &"ink")
	for child: Node in button.get_children():
		if child is Label:
			child.add_theme_color_override("font_color", ink)
	button.queue_redraw()


static func apply_volume_value(label: Label, preview: bool) -> void:
	label.add_theme_stylebox_override("normal", box(color_for(label, &"inward_preview" if preview else &"paper"), color_for(label, &"structure") if preview else Color.TRANSPARENT, 2))
	label.add_theme_color_override("font_color", color_for(label, &"ink" if preview else &"paper_ink"))


static func attach_state(control: Control, directory: bool = false) -> void:
	control.set_meta("settings_directory", directory)
	control.draw.connect(draw_control.bind(control))
	for signal_name: String in ["focus_entered", "focus_exited", "mouse_entered", "mouse_exited"]:
		control.connect(signal_name, control.queue_redraw)
	if control is BaseButton:
		control.button_down.connect(func() -> void:
			control.set_meta("settings_press", true)
			control.queue_redraw())
		control.button_up.connect(func() -> void:
			control.set_meta("settings_press", false)
			control.queue_redraw())
	elif control is HSlider:
		control.value_changed.connect(func(_value: float) -> void: control.queue_redraw())


static func draw_control(control: Control) -> void:
	var paper_ink_color := color_for(control, &"paper_ink")
	var directory: bool = control.get_meta("settings_directory", false)
	var selected: bool = directory and control is BaseButton and control.button_pressed
	var context := "filed" if selected else ("dark" if directory else "paper")
	var rect := Rect2(Vector2.ZERO, control.size)
	if control is HSlider:
		var track := Rect2(12, floorf(control.size.y / 2.0) - 4, control.size.x - 24, 8)
		control.draw_rect(track, paper_ink_color)
		control.draw_rect(track.grow(-2), color_for(control, &"paper"))
		var fill := track.grow(-2)
		var extent: float = maxf(control.max_value - control.min_value, 0.000001)
		var committed := clampf((float(control.get_meta("settings_committed_value", control.value)) - control.min_value) / extent, 0.0, 1.0)
		fill.size.x = floorf(fill.size.x * committed)
		control.draw_rect(fill, color_for(control, &"filed"))
		var thumb := Rect2(Vector2(track.position.x + (track.size.x - 16) * control.ratio, track.position.y - 8), Vector2(16, 24))
		control.draw_rect(thumb, color_for(control, &"face"))
	var disabled: bool = (control is BaseButton and control.disabled) or (control is Slider and not control.editable)
	var unavailable: bool = disabled and control.get_meta("settings_unavailable", false)
	if selected:
		control.draw_line(Vector2(rect.size.x - 2, 2), Vector2(rect.size.x - 2, rect.size.y - 2), paper_ink_color, 2)
	if unavailable:
		draw_unavailable(control, rect, context)
	elif disabled:
		var ink: Color = color_for(control, &"structure" if context == "dark" else &"paper_ink")
		control.draw_line(Vector2(rect.size.x - 8, 8), Vector2(rect.size.x - 8, rect.size.y - 8), ink, 2)
		control.draw_line(Vector2(rect.size.x - 12, 8), Vector2(rect.size.x - 4, 8), ink, 2)
		control.draw_line(Vector2(rect.size.x - 12, rect.size.y - 8), Vector2(rect.size.x - 4, rect.size.y - 8), ink, 2)
	elif control.get_global_rect().has_point(control.get_global_mouse_position()):
		var ink: Color = color_for(control, &"structure" if context == "dark" else &"paper_ink")
		for corner: Vector2 in [Vector2(2, 2), Vector2(rect.size.x - 2, rect.size.y - 2)]:
			var direction := 1.0 if corner.x == 2 else -1.0
			control.draw_line(corner, corner + Vector2(12 * direction, 0), ink, 2)
			control.draw_line(corner, corner + Vector2(0, 12 * direction), ink, 2)
	if not disabled and control.get_meta("settings_press", false):
		var ink: Color = color_for(control, &"structure" if context == "dark" else &"paper_ink")
		control.draw_line(Vector2(4, rect.size.y - 6), Vector2(rect.size.x - 4, rect.size.y - 6), ink, 2)
	if control.has_focus():
		draw_focus(control, rect, context)


static func draw_focus(control: Control, rect: Rect2, context: String) -> void:
	var outer: Color = color_for(control, &"ink" if context == "dark" else &"habitat")
	var gap: Color = color_for(control, &"face" if context == "dark" else (&"filed" if context == "filed" else &"paper"))
	var inner: Color = color_for(control, &"focus" if context == "dark" else (&"paper_ink" if context == "filed" else &"paper_focus"))
	control.draw_rect(rect.grow(7), outer, false, 2)
	control.draw_rect(rect.grow(5), gap, false, 2)
	control.draw_rect(rect.grow(3), inner, false, 2)


static func draw_unavailable(control: Control, rect: Rect2, context: String) -> void:
	var ink: Color = color_for(control, &"structure" if context == "dark" else &"paper_ink")
	control.draw_rect(rect.grow(-1), ink, false, 2)
	for y: int in range(int(rect.position.y) + 8, int(rect.end.y) - 4, 8):
		control.draw_line(Vector2(rect.end.x - 10, y), Vector2(rect.end.x - 4, y - 4), ink, 2)


static func check_icon(checked: bool, roles: Dictionary = ROLES) -> ImageTexture:
	var image := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	image.fill_rect(Rect2i(2, 2, 20, 20), roles.paper_ink)
	image.fill_rect(Rect2i(4, 4, 16, 16), roles.paper)
	if checked:
		image.fill_rect(Rect2i(7, 7, 10, 10), roles.filed)
		image.fill_rect(Rect2i(8, 11, 8, 2), roles.paper_ink)
	return ImageTexture.create_from_image(image)


static func arrow_icon(roles: Dictionary = ROLES) -> ImageTexture:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for row: int in range(4):
		image.fill_rect(Rect2i(2 + row, 6 + row, 12 - row * 2, 1), roles.paper_ink)
	return ImageTexture.create_from_image(image)


class StateSpecimen extends Control:
	var state: String
	var caption: Label

	func _init(specimen_state: String) -> void:
		state = specimen_state
		name = state
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(248, 56)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption = Label.new()
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(caption)
		caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		caption.offset_left = 20
		caption.offset_right = -16

	func _draw() -> void:
		var filed_color := SettingsTheme.color_for(self, &"filed")
		var paper_ink_color := SettingsTheme.color_for(self, &"paper_ink")
		var rect := Rect2(Vector2(8, 8), size - Vector2(16, 16))
		if state == "Selected":
			draw_rect(rect, filed_color)
			draw_rect(rect.grow(-1), paper_ink_color, false, 2)
			draw_line(rect.position + Vector2(4, 2), Vector2(rect.position.x + 4, rect.end.y - 2), paper_ink_color, 2)
		elif state == "Focus":
			SettingsTheme.draw_focus(self, rect, "paper")
		elif state == "Warning":
			draw_line(rect.position, Vector2(rect.end.x, rect.position.y), paper_ink_color, 2)
			draw_line(rect.position + Vector2(0, 4), Vector2(rect.end.x, rect.position.y + 4), paper_ink_color, 2)
			var p := rect.position + Vector2(8, 16)
			draw_polyline(PackedVector2Array([p + Vector2(0, 12), p + Vector2(6, 0), p + Vector2(12, 12), p + Vector2(0, 12)]), paper_ink_color, 2)
		else:
			SettingsTheme.draw_unavailable(self, rect, "paper")
