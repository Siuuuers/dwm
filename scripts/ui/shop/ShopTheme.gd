extends RefCounted

const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
const PALETTES := preload("res://scripts/ui/minesweeper/MinesweeperPaletteRegistry.gd")
const WEEK_TINT := preload("res://scripts/ui/theme/WeekTint.gd")
static var _english_labels := "".join(ShopCopy._TEXT.en.values()) + "0123456789 /:$+−×" + ShopCopy.price("en", 2, "minesweeper_coin")
static var _outside_printable := RegEx.create_from_string("[^\\x20-\\x7E−×]")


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
	return build_from_roles(locale, percent, resolve(palette, day, high_contrast, colour_preset), font_style)

static func build_scene(locale: String, percent: int, palette: StringName, high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel") -> Theme:
	return build_from_roles(locale, percent, resolve_scene(palette, high_contrast, colour_preset), font_style)

static func build_from_roles(locale: String, percent: int, roles: Dictionary, font_style: String, catalog: Variant = null) -> Theme:
	if roles.is_empty():
		return null
	var selected := _catalog_font(locale, percent, font_style, catalog)
	if selected == null: return null
	var result := Theme.new()
	result.set_block_signals(true)
	result.default_font = selected
	result.default_font_size = TYPOGRAPHY.font_size(locale, percent, 20, font_style)
	var empty := StyleBoxEmpty.new()
	const BUTTON_STATES := [&"normal", &"hover", &"pressed", &"disabled", &"focus"]
	for state: StringName in BUTTON_STATES:
		result.set_stylebox(state, &"Button", empty)
	for role: String in roles:
		result.set_color(role, &"Shop", roles[role])
	result.set_color(&"font_color", &"Label", roles.primary_ink)
	const BUTTON_COLORS := [&"font_color", &"font_hover_color", &"font_pressed_color",
		&"font_focus_color", &"font_disabled_color"]
	var ink: Color = roles.primary_dark_copy
	for state: StringName in BUTTON_COLORS:
		result.set_color(state, &"Button", ink)
	result.set_block_signals(false)
	return result

static func _catalog_font(locale: String, percent: int, font_style: String, catalog: Variant) -> Font:
	if locale == "en" and font_style == "pixel" and percent == 100 and catalog is Array:
		var primary := TYPOGRAPHY.font(locale, percent, font_style)
		if primary != null and _covers_english_catalog(primary, catalog):
			var variation := FontVariation.new()
			variation.base_font = primary
			variation.variation_face_index = (primary as FontFile).get_face_index(0)
			return variation
	return TYPOGRAPHY.multilingual_font(locale, percent, font_style)


static func _covers_english_catalog(primary: Font, catalog: Array) -> bool:
	var strings := PackedStringArray()
	for record: Dictionary in catalog:
		strings.append(record.get("name", ""))
		strings.append(record.get("description", ""))
	var text := "".join(strings)
	var unusual := _outside_printable.search(text)
	while unusual != null:
		var codepoint := text.unicode_at(unusual.get_start())
		if codepoint >= 128 or not primary.has_char(codepoint): return false
		unusual = _outside_printable.search(text, unusual.get_end())
	if primary == TYPOGRAPHY.font("en", 100): return true
	text += _english_labels
	for codepoint in range(32, 127):
		if not primary.has_char(codepoint) and String.chr(codepoint) in text: return false
	return primary.has_char(0x2212) and primary.has_char(0x00D7)
