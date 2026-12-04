extends SceneTree

const Writer = preload("res://scripts/validation/CanonicalJsonWriter.gd")
const Parser = preload("res://scripts/validation/StrictJson.gd")

func _initialize() -> void:
	var folder := OS.get_environment("HISTORY_GAME")
	var cases:={}
	for locale: String in ["en","ja","ko","zh_CN","zh_HK"]:
		var doc:=Parser.parse_object(FileAccess.get_file_as_string(folder.path_join("localization/story/"+locale+".json")))
		if not doc.ok:quit(2);return
		cases[locale]=doc.value
	for key: String in cases:
		var digest:=Writer.sha256(cases[key])
		var iterations:=12
		var start:=Time.get_ticks_usec()
		for i in iterations:
			if Writer.sha256(cases[key])!=digest:quit(3);return
		print("ENCODE ",JSON.stringify([key,iterations,Time.get_ticks_usec()-start,digest]))
	quit()
