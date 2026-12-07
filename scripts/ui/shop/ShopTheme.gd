extends RefCounted

const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
const PALETTES := preload("res://scripts/ui/minesweeper/MinesweeperPaletteRegistry.gd")
const WEEK_TINT := preload("res://scripts/ui/theme/WeekTint.gd")


static func resolve(palette: StringName, day: int = 1, high_contrast: bool = false,
		colour_preset: String = "standard") -> Dictionary:
	return _resolve_context(palette, day, high_contrast, colour_preset, false)

static func resolve_scene(palette: StringName, high_contrast: bool = false, colour_preset: String = "standard") -> Dictionary:
	return _resolve_context(palette, null, high_contrast, colour_preset, true)

static func _resolve_context(palette: StringName, day: Variant = 1, high_contrast: bool = false, colour_preset: String = "standard", scene: bool = false) -> Dictionary:
	if not scene and day not in range(1, 8): return {}
	var authored := PALETTES.resolve(palette, high_contrast, colour_preset)
	if authored.is_empty(): return {}
	var tint: float = 0.0 if scene or high_contrast else WEEK_TINT.tint_for_day(day)
	var surfaces := PALETTES.room_surfaces(authored, tint, colour_preset)
	var laminate: Color = authored.secondary_dark_copy
	if tint > 0.0: laminate = WEEK_TINT.room_color("paper", laminate, tint, colour_preset)
	return {
		"habitat": surfaces.habitat,
		"controlled_face": surfaces.controlled_face,
		"paper": surfaces.paper,
		"laminate": laminate,
		"structure": surfaces.paper_structure,
		"scroll_track": surfaces.paper_structure,
		"primary_ink": authored.primary_paper_copy,
		"secondary_ink": authored.secondary_paper_copy,
		"primary_dark_copy": authored.primary_dark_copy,
		"secondary_dark_copy": authored.secondary_dark_copy,
		"dark_registration": authored.dark_registration,
		"scroll_thumb": authored.dark_scroll_thumb,
		"selected_plane": authored.selected_plane,
		"selected_ink": authored.selected_ink,
		"dark_focus_outer": authored.dark_focus_outer,
		"dark_focus_inner": authored.dark_focus_inner,
		"laminate_focus_outer": authored.filed_focus_outer,
		"laminate_focus_inner": authored.filed_focus_inner,
		"paper_focus_outer": authored.paper_focus_outer,
		"paper_focus_inner": authored.paper_focus_inner,
	}


static func build(locale: String, percent: int, palette: StringName, day: int = 1,
		high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel") -> Theme:
	return _build_context(locale, percent, palette, day, high_contrast, colour_preset, font_style, false)

static func build_scene(locale: String, percent: int, palette: StringName, high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel") -> Theme:
	return _build_context(locale, percent, palette, null, high_contrast, colour_preset, font_style, true)

static func _build_context(locale: String, percent: int, palette: StringName, day: Variant = 1, high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel", scene: bool = false, catalog: Variant = null) -> Theme:
	var roles: Dictionary = _resolve_context(palette, day, high_contrast, colour_preset, scene)
	if roles.is_empty():
		return null
	var result := Theme.new()
	result.default_font = _catalog_font(locale, percent, font_style, catalog)
	if result.default_font == null: return null
	result.default_font_size = TYPOGRAPHY.font_size(locale, percent, 20, font_style)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		result.set_stylebox(state, "Button", StyleBoxEmpty.new())
	for role: String in roles:
		result.set_color(role, "Shop", roles[role])
	result.set_color("font_color", "Label", roles.primary_ink)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		result.set_color(state, "Button", roles.primary_dark_copy)
	result.set_color("font_disabled_color", "Button", roles.primary_dark_copy)
	return result

static func _catalog_font(locale: String, percent: int, font_style: String, catalog: Variant) -> Font:
	if locale == "en" and font_style == "pixel" and percent == 100 and catalog is Array:
		var primary := TYPOGRAPHY.font(locale, percent, font_style)
		if primary != null and _covers_english_catalog(primary, catalog):
			var variation := FontVariation.new()
			variation.base_font = primary
			return variation
	return TYPOGRAPHY.multilingual_font(locale, percent, font_style)


static func _covers_english_catalog(primary: Font, catalog: Array) -> bool:
	var strings := PackedStringArray(ShopCopy._TEXT.en.values())
	strings.append("0123456789 /:$+−×")
	strings.append(ShopCopy.price("en", 2, "minesweeper_coin"))
	for record: Dictionary in catalog:
		strings.append(record.get("name", ""))
		strings.append(record.get("description", ""))
	for text in strings:
		for index in text.length():
			var codepoint := text.unicode_at(index)
			if codepoint > 127 and codepoint not in [0x2212, 0x00D7]: return false
			if not primary.has_char(codepoint): return false
	return true
