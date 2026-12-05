extends SceneTree
func _initialize() -> void:
	for locale: String in ["hc","jp","kr","sc"]:
		var a := load("res://"+locale+"-base.res") as FontFile
		var b := load("res://"+locale+"-three.res") as FontFile
		var source := FileAccess.get_file_as_bytes(OS.get_environment("FONT_SOURCE")+"/source-han-sans-"+locale+"-regular.otf")
		if a==null or b==null or source.is_empty() or a.data!=b.data or b.data!=source:quit(1);return
		var chars := a.get_supported_chars()
		if chars!=b.get_supported_chars() or a.get_font_name()!=b.get_font_name():quit(2);return
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(source)
		print("FONT ",JSON.stringify([locale,hash.finish().hex_encode(),chars.length(),a.get_font_name()]))
	quit()
