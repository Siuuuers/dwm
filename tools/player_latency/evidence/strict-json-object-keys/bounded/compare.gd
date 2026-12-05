extends SceneTree

func frozen(value: Variant, expected: bool) -> bool:
	if typeof(value) == TYPE_DICTIONARY:
		if value.is_read_only() != expected: return false
		for key in value:
			if not frozen(value[key], expected): return false
	elif typeof(value) == TYPE_ARRAY:
		if value.is_read_only() != expected: return false
		for entry in value:
			if not frozen(entry, expected): return false
	return true

func _initialize() -> void:
	var base = load("res://base.gd")
	var candidate = load("res://candidate.gd")
	var corpus: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("JSON_CORPUS")))
	var accepted := 0
	for doc in corpus:
		for readonly in [false,true]:
			var a: Dictionary = base.parse_object(doc,readonly)
			var b: Dictionary = candidate.parse_object(doc,readonly)
			if var_to_bytes(a) != var_to_bytes(b) or a.is_read_only()!=b.is_read_only() or (a.ok and not frozen(b.value,readonly)):
				printerr("DIFFERENCE ", doc); quit(2); return
			if a.ok: accepted+=1
	print("MATCH ",corpus.size()*2," cases, ",accepted," accepted")
	quit()
