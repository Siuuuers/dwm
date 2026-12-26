extends Label

const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
const PHRASES := ["startup.connection", "startup.staging", "startup.archive", "startup.signal"]

var _line: String
var _dots := 0

func _ready() -> void:
	# The startup loader installs the title's locale and preferences on its deferred turn.
	_show_prompt.call_deferred()

func _show_prompt() -> void:
	var localization := get_node_or_null("/root/LocalizationManager")
	if localization == null or not localization.has_key(PHRASES[0]): return
	var profile := get_node("/root/ProfileManager")
	var locale: String = localization.get_locale()
	var percent: int = profile.get_preference("preferences.accessibility.text_size", 100)
	var style: String = profile.get_preference("preferences.accessibility.font_style", "pixel")
	add_theme_font_override("font", TYPOGRAPHY.font(locale, percent, style))
	add_theme_font_size_override("font_size", TYPOGRAPHY.font_size(locale, percent, 24, style))
	var seen: Dictionary = profile.get_profile_snapshot().get("witnessed_caption_variants", {})
	_line = "> " + localization.t(PHRASES[seen.size() % PHRASES.size()])
	text = _line
	if not get_node("/root/AccessibilityManager").should_reduce_motion():
		$Dots.start()

func _advance_dots() -> void:
	_dots = (_dots + 1) % 4
	text = _line + ".".repeat(_dots)
