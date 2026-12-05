extends SceneTree
func _initialize() -> void:
	var path := OS.get_environment("DWM_FONT_RESOURCE")
	var t0 := Time.get_ticks_usec()
	var font := load(path) as FontFile
	var t1 := Time.get_ticks_usec()
	var family := font.get_font_name()
	var t2 := Time.get_ticks_usec()
	var measurements := []
	for size in [16,24,30,36]:
		for sample in ["香港繁體字龍龜","かなカナ漢字","한글 漢字","abc AV"]:
			measurements.append(str(font.get_string_size(sample,HORIZONTAL_ALIGNMENT_LEFT,-1,size)))
	var t3 := Time.get_ticks_usec()
	var chars := font.get_supported_chars()
	print("FACE ",JSON.stringify([t1-t0,t2-t1,t3-t2,family,chars.length(),chars.sha256_text(),measurements]))
	quit()
