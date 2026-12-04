extends SceneTree
const BASE=preload("res://base.gd")
const TRIAL=preload("res://trial.gd")
const PARSER=preload("res://scripts/validation/StrictJson.gd")
func _initialize() -> void:
	var cases:={}
	for locale: String in ["en","ja","ko","zh_CN","zh_HK"]:
		var path:=OS.get_environment("HISTORY_GAME").path_join("localization/story").path_join(locale+".json")
		var parsed:=PARSER.parse_object(FileAccess.get_file_as_string(path))
		if not parsed.ok:quit(2);return
		cases[locale]=parsed.value
	for sample: String in ["live","resume"]:
		var path:=OS.get_environment("WRITER_SAMPLES").path_join(sample+".json")
		var parsed:=PARSER.parse_object(FileAccess.get_file_as_string(path))
		if not parsed.ok:quit(2);return
		cases[sample]=parsed.value
	var keys:=cases.keys()
	var hashes:={}
	for key: String in keys:
		var base:=BASE.stringify(cases[key])
		if not base.ok or base!=TRIAL.stringify(cases[key]):quit(3);return
		hashes[key]=base.value.sha256_text()
	for pair in 8:
		for index in keys.size():
			var key:String=keys[(pair+index)%keys.size()]
			for offset in 2:
				var trial:bool=(pair+index+offset)%2==1
				var writer:GDScript=TRIAL if trial else BASE
				var start:=Time.get_ticks_usec()
				for i in 12:
					if writer.sha256(cases[key])!=hashes[key]:quit(4);return
				print("PAIR ",JSON.stringify([pair,key,trial,(Time.get_ticks_usec()-start)/12.0]))
	quit()
