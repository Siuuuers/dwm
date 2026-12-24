extends SceneTree
## Run with --headless --script tests/manual/benchmark_multilingual_font.gd.
## Time first use separately from repeated Settings and Shop font selection.
const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")


func _initialize() -> void:
	if OS.get_cmdline_user_args().has("--pixel-sizes"):
		for percent in [125, 150]:
			if not _measure_pixel_size(percent):
				quit(1)
				return
		quit()
		return
	if OS.get_cmdline_user_args().has("--first-story"):
		_measure_first_story()
		return
	if OS.get_cmdline_user_args().has("--fallback-only"):
		_measure_fallback.call_deferred()
		return
	for style: String in ["readable", "pixel"]:
		var start := Time.get_ticks_usec()
		var first := TYPOGRAPHY.multilingual_font("ja", 100, style)
		var cold := Time.get_ticks_usec() - start
		if first == null or first.fallbacks.size() != 4:
			quit(1)
			return
		var samples: Array[int] = []
		for sample in 8:
			start = Time.get_ticks_usec()
			for i in 10000:
				TYPOGRAPHY.multilingual_font("ja", 100, style)
			if sample > 0:
				samples.append(Time.get_ticks_usec() - start)
		samples.sort()
		print("%s first_us=%d median_10000_us=%d" % [style, cold, samples[3]])
	for style: String in ["readable", "pixel"]:
		if not _measure_story_fonts(style):
			quit(1)
			return
	_finish.call_deferred()


func _measure_pixel_size(percent: int) -> bool:
	var before := OS.get_static_memory_usage()
	var start := Time.get_ticks_usec()
	var font := TYPOGRAPHY.multilingual_font("ja", percent, "pixel")
	if font == null or font.fallbacks.size() != 4: return false
	var loaded := Time.get_ticks_usec() - start
	var extent := Vector2.ZERO
	var size := TYPOGRAPHY.font_size("ja", percent)
	for face: Font in [font] + font.fallbacks:
		extent += face.get_string_size("Wi直令漢字かな한글", HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var elapsed := Time.get_ticks_usec() - start
	print("percent=%d load_us=%d shaped_us=%d bytes=%d extent=%s" % [
		percent, loaded, elapsed, OS.get_static_memory_usage() - before, extent])
	return extent == (Vector2(1380, 210) if percent == 125 else Vector2(1650, 240))


func _measure_first_story() -> void:
	var theme := TYPOGRAPHY.multilingual_font("ja", 100, "readable")
	if theme == null or theme.fallbacks.size() != 4:
		quit(1)
		return
	var before := OS.get_static_memory_usage()
	var start := Time.get_ticks_usec()
	var height := 0.0
	for locale: String in ["en", "zh_CN", "zh_HK", "ja", "ko"]:
		var face := TYPOGRAPHY.story_font(locale, 100, "readable")
		if face == null:
			quit(1)
			return
		height += face.get_height(24)
	print("story_first_us=%d bytes=%d height=%s" % [Time.get_ticks_usec() - start, OS.get_static_memory_usage() - before, height])
	_finish.call_deferred()


func _finish() -> void:
	await root.get_node("ApplicationBootstrap").request_quit()


func _measure_story_fonts(style: String) -> bool:
	const LOCALES := ["en", "zh_CN", "zh_HK", "ja", "ko", "zh-CN", "zh-HK"]
	for locale: String in LOCALES:
		for percent: int in [100, 125, 150]:
			if TYPOGRAPHY.story_font(locale, percent, style) == null: return false
	for sample in 12:
		var start := Time.get_ticks_usec()
		for i in 21000:
			TYPOGRAPHY.story_font(LOCALES[i % LOCALES.size()], 100 + 25 * (i % 3), style)
		print("%s story_sample=%d lookup_21000_us=%d" % [style, sample, Time.get_ticks_usec() - start])
	return true


func _measure_fallback() -> void:
	const PATH := "res://assets/ui/contacts/fonts/dejavu-sans-fallback.ttf"
	var reference := ResourceLoader.load(PATH, "FontFile", ResourceLoader.CACHE_MODE_IGNORE) as FontFile
	if reference == null:
		quit(1)
		return
	for sample in 105:
		var start := Time.get_ticks_usec()
		var font := ResourceLoader.load(PATH, "FontFile", ResourceLoader.CACHE_MODE_IGNORE) as FontFile
		var elapsed := Time.get_ticks_usec() - start
		if font == null or font.data != reference.data:
			quit(1)
			return
		print("fallback_sample=%d us=%d" % [sample, elapsed])
	await _finish()
