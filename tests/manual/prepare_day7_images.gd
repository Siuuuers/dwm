extends SceneTree

func _initialize() -> void:
	for id: String in ["picture1", "picture3"]:
		var path := "res://art/pictures/" + id + ".png"
		var picture := Image.load_from_file(path)
		if picture == null or picture.is_empty():
			quit(1)
			return
		picture.convert(Image.FORMAT_RGBA8)
		if picture.save_png(path) != OK:
			quit(1)
			return
	quit(0)
