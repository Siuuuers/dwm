extends SceneTree


func _initialize() -> void:
	var font := FontFile.new()
	font.resource_scene_unique_id = "FontFile_xcick"
	font.data = FileAccess.get_file_as_bytes("res://faces.ttc")
	if font.get_face_count() != 5:
		quit(1)
		return
	quit(ResourceSaver.save(font, "res://faces.res", ResourceSaver.FLAG_COMPRESS))
