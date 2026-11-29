extends RefCounted

const PALETTES := preload("res://scripts/settings/SettingsPaletteRegistry.gd")
const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")

static func build(locale: String, percent: int, palette: StringName, font_style: String = "pixel") -> Theme:
	var roles: Dictionary = PALETTES.resolve(palette, false, "standard")
	var result := Theme.new()
	result.default_font = TYPOGRAPHY.font(locale, percent, font_style)
	if result.default_font == null: return null
	result.default_font_size = TYPOGRAPHY.gallery_font_size(percent)
	result.set_constant("line_spacing", "Label", 0)
	result.set_constant("paragraph_spacing", "Label", 0)
	for role: String in roles: result.set_color(role, "Gallery", roles[role])
	result.set_color("error_rule", "Gallery", roles.danger)
	result.set_color("error_ink", "Gallery", roles.ink)
	result.set_color("information_rule", "Gallery", roles.structure)
	result.set_color("font_color", "Label", roles.paper_ink)
	for state: String in ["normal", "hover", "hover_pressed", "pressed", "disabled", "focus"]:
		result.set_stylebox(state, "Button", StyleBoxEmpty.new())
	result.set_type_variation("GalleryPaperAction", "Button")
	result.set_type_variation("GalleryDarkAction", "Button")
	for target: String in ["GalleryDarkAction", "GalleryPaperAction"]:
		var ink: Color = roles.paper_ink if target == "GalleryPaperAction" else roles.ink
		var focus_ink: Color = roles.paper_focus if target == "GalleryPaperAction" else roles.focus
		for state: String in ["hover", "pressed", "focus"]:
			result.set_stylebox(state, target, ActionStyle.new(StringName(state), ink, focus_ink))
		result.set_stylebox("hover_pressed", target, result.get_stylebox("pressed", target))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		result.set_color(state, "Button", roles.ink)
	return result

class ActionStyle extends StyleBox:
	var state: StringName
	var ink: Color
	var focus_ink: Color

	func _init(kind: StringName = &"", primary := Color.WHITE, secondary := Color.WHITE) -> void:
		state = kind
		ink = primary
		focus_ink = secondary
		set_content_margin_all(0)

	func _get_draw_rect(rect: Rect2) -> Rect2:
		return rect.grow(8) if state == &"focus" else rect

	func _draw(canvas: RID, rect: Rect2) -> void:
		match state:
			&"hover":
				RenderingServer.canvas_item_add_rect(canvas, Rect2(rect.position, Vector2(2, rect.size.y)), ink)
			&"pressed":
				RenderingServer.canvas_item_add_rect(canvas, Rect2(rect.position, Vector2(rect.size.x, 2)), ink)
			&"focus":
				_ring(canvas, rect.grow(8), ink)
				_ring(canvas, rect.grow(4), focus_ink)

	func _ring(canvas: RID, rect: Rect2, color: Color) -> void:
		RenderingServer.canvas_item_add_rect(canvas, Rect2(rect.position, Vector2(rect.size.x, 2)), color)
		RenderingServer.canvas_item_add_rect(canvas, Rect2(rect.position + Vector2(0, rect.size.y - 2), Vector2(rect.size.x, 2)), color)
		RenderingServer.canvas_item_add_rect(canvas, Rect2(rect.position + Vector2(0, 2), Vector2(2, rect.size.y - 4)), color)
		RenderingServer.canvas_item_add_rect(canvas, Rect2(rect.position + Vector2(rect.size.x - 2, 2), Vector2(2, rect.size.y - 4)), color)
