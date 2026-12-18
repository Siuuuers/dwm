extends SceneTree

const SETTINGS := preload("res://scripts/ui/SettingsTheme.gd")
const ITERATIONS := 100


func _initialize() -> void:
	_measure.call_deferred()


func _measure() -> void:
	var source := SETTINGS.build("en", 100)
	if not _valid(source):
		quit(1)
		return
	for sample in 12:
		var settings: Theme
		var dialog: Theme
		var start := Time.get_ticks_usec()
		for i in ITERATIONS:
			settings = SETTINGS.build("en", 100)
		var middle := Time.get_ticks_usec()
		for i in ITERATIONS:
			dialog = SETTINGS.confirmation_theme(source, 24, false)
		var end := Time.get_ticks_usec()
		if not _valid(settings) or not _valid(dialog) or dialog.default_font != source.default_font:
			quit(1)
			return
		print("sample=%d iterations=%d settings_us=%d dialog_us=%d" % [
			sample, ITERATIONS, middle - start, end - middle])
	await root.get_node("ApplicationBootstrap").request_quit()


func _valid(theme: Theme) -> bool:
	return theme != null and not theme.is_blocking_signals() and theme.default_font != null \
		and theme.default_font_size == 24 and theme.has_stylebox("normal", "Button")
