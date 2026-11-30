extends RefCounted

const DESKTOP := preload("res://scripts/ui/desktop/DesktopTheme.gd")
const PALETTES := preload("res://scripts/settings/SettingsPaletteRegistry.gd")
const ROLES := ["habitat", "face", "paper", "paper_ink", "ink", "structure",
	"filed", "focus", "paper_focus", "danger", "destructive"]

static func build(locale: String, percent: int, palette: StringName = &"after_hours", day: int = 1,
		high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel") -> Theme:
	if day < 1 or day > 7: return null
	return build_scene(locale, percent, palette, high_contrast, colour_preset, font_style)

static func build_scene(locale: String, percent: int, palette: StringName = &"after_hours", high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel") -> Theme:
	var roles: Dictionary = PALETTES.resolve(palette, high_contrast, colour_preset)
	if roles.is_empty():
		return null
	var result := DESKTOP.build_from_roles(locale, percent, roles, font_style)
	if result == null: return null
	for role: String in ROLES:
		result.set_color(role, "Backup", roles[role])
	return result
