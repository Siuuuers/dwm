extends SceneTree
const BASE := preload("baseline.gd")
const DRAFT := preload("draft.gd")
const FORMATTED := preload("formatted.gd")
const READER := preload("res://scripts/validation/StrictJson.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var raw: Dictionary = READER.parse_object(FileAccess.get_file_as_string("res://tests/manual/encoding_bench/day7.json")).value
	var reference: Dictionary = BASE.decode(raw)
	if not reference.ok or reference.value.witnessed_caption_variants.size() != 836:
		quit(1)
		return
	for mode: String in OS.get_environment("ORDER").split(","):
		var decoder: Script = {"base":BASE, "draft":DRAFT, "formatted":FORMATTED}[mode]
		var elapsed := []
		for index in 13:
			var start := Time.get_ticks_usec()
			var decoded: Dictionary = decoder.decode(raw)
			var duration := Time.get_ticks_usec() - start
			if decoded != reference:
				quit(1)
				return
			if index > 0: elapsed.append(duration)
		print("ENCODE ", mode, " ", JSON.stringify(elapsed))
	print("MATCHED 836")
	quit()
