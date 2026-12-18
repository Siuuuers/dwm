extends SceneTree
## Run with --headless --script tests/manual/benchmark_multilingual_font.gd.
## Time first use separately from repeated Settings and Shop font selection.
const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")


func _initialize() -> void:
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
	quit()
