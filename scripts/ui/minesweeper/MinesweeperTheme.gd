extends RefCounted

const WEEK_TINT := preload("res://scripts/ui/theme/WeekTint.gd")
const PALETTE_REGISTRY := preload("res://scripts/ui/minesweeper/MinesweeperPaletteRegistry.gd")

const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")

static var _last_context: Array = []
static var _last_theme: Theme

static func build(locale: String, percent: int, palette: StringName, high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel", day: int = 1) -> Theme:
	return _build_context(locale, percent, palette, high_contrast, colour_preset, font_style, day, false)

static func build_scene(locale: String, percent: int, palette: StringName, high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel") -> Theme:
	return _build_context(locale, percent, palette, high_contrast, colour_preset, font_style, null, true)

static func _build_context(locale: String, percent: int, palette: StringName, high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel", day: Variant = 1, scene: bool = false) -> Theme:
	locale = locale.replace("_","-")
	if not scene and day not in range(1, 8): return null
	var context := [locale, percent, palette, high_contrast, colour_preset, font_style, null if scene else day, scene]
	if context == _last_context: return _copy_theme(_last_theme)
	if not TYPOGRAPHY.supports(locale) or percent not in [100,125,150]:
		return null
	var roles := PALETTE_REGISTRY.resolve(palette, high_contrast, colour_preset)
	if roles.is_empty():
		return null
	var theme := Theme.new()
	theme.default_font = TYPOGRAPHY.font(locale, percent, font_style)
	if theme.default_font == null: return null
	theme.default_font_size = TYPOGRAPHY.font_size(locale, percent, 20, font_style)
	for role: StringName in roles:
		theme.set_color(role, &"Minesweeper", roles[role])
	if not scene and not high_contrast and day > 1:
		var surfaces := PALETTE_REGISTRY.room_surfaces(roles, WEEK_TINT.tint_for_day(day), colour_preset)
		for role: StringName in surfaces:
			theme.set_color(role, &"Minesweeper", surfaces[role])
	_last_theme = theme
	_last_context = context
	return _copy_theme(theme)

static func _copy_theme(source: Theme) -> Theme:
	var copy := Theme.new()
	copy.merge_with(source)
	return copy
