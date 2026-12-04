extends SceneTree

const Writer = preload("res://scripts/validation/CanonicalJsonWriter.gd")
const Parser = preload("res://scripts/validation/StrictJson.gd")

func _initialize() -> void:
	var folder := OS.get_environment("HISTORY_FIXTURE")
	var unique := {}
	var repeated := []
	for i in 256:
		unique["field_%d"%i]="value_%d"%i
		repeated.append({"field":"value","index":i})
	var cases:={"short":{"action":"save","status":"saved"}, "distinct":unique, "repeated":repeated}
	for rel: String in ["saves/slot_1.json","profile.json"]:
		var doc:=Parser.parse_object(FileAccess.get_file_as_string(folder.path_join(rel)))
		if not doc.ok:quit(2);return
		cases[rel]=doc.value
	for name: String in ["live","resume"]:
		var captured:=Parser.parse_object(FileAccess.get_file_as_string(OS.get_environment("WRITER_SAMPLES").path_join(name+".json")))
		if not captured.ok:quit(4);return
		cases[name]=captured.value
	for key: String in cases:
		var digest:=Writer.sha256(cases[key])
		var iterations:=100 if key!="short" else 1000
		var start:=Time.get_ticks_usec()
		for i in iterations:
			if Writer.sha256(cases[key])!=digest:quit(3);return
		print("ENCODE ",JSON.stringify([key,iterations,Time.get_ticks_usec()-start,digest]))
	quit()
