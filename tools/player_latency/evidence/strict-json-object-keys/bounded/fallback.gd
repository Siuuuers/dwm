extends SceneTree

func _initialize() -> void:
	var values := {}
	for i in 256:
		values["chapter.%d.東京\"test" % i]=i
	var inputs := [JSON.stringify(values), "{\""+ "x".repeat(262144), "{\"bad\n"+"x".repeat(262144)+"\":0}"]
	var base = load("res://base.gd")
	var candidate = load("res://candidate.gd")
	for j in inputs.size():
		var doc: String = inputs[j]
		var expected: Dictionary=base.parse_object(doc)
		for i in 18:
			for k in 2:
				var use_base := (i+k)%2==0
				var parser = base if use_base else candidate
				var start := Time.get_ticks_usec()
				var result: Dictionary = parser.parse_object(doc)
				var elapsed := Time.get_ticks_usec()-start
				if var_to_bytes(result)!=var_to_bytes(expected): quit(2);return
				if i>1: print("FALLBACK ",JSON.stringify([j,i,"base" if use_base else "three",elapsed]))
	quit()
