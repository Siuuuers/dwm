extends SceneTree
func _initialize() -> void:
	var face := load("res://original.res") as FontFile
	if not face: quit(1);return
	var before := face.get_supported_chars()
	var family := face.get_font_name()
	face.data = FileAccess.get_file_as_bytes("res://fallback.woff")
	print("FONT ",JSON.stringify([family,before.length(),face.get_font_name(),face.get_supported_chars().length()]))
	if before.is_empty() or face.get_supported_chars()!=before or face.get_font_name()!=family: quit(2);return
	quit(ResourceSaver.save(face,"res://woff.res"))
