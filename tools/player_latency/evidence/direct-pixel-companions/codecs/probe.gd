extends SceneTree

func _initialize() -> void:
	var paths := ["zh_hans", "zh_hant", "ja", "ko"]
	var fonts: Array[FontFile] = []
	var measured := {}
	for suffix: String in paths:
		var path := "res://fusion-pixel-10px-proportional-%s.res" % suffix
		var start := Time.get_ticks_usec()
		var font := load(path) as FontFile
		measured[suffix] = Time.get_ticks_usec() - start
		if font == null:
			quit(1)
			return
		fonts.append(font)
	var hashes := {}
	for i in paths.size():
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(fonts[i].data)
		hashes[paths[i]] = ctx.finish().hex_encode()
	print("FACES ", JSON.stringify([measured, hashes]))
	quit()
