extends SceneTree

func _initialize() -> void:
	for file in DirAccess.get_files_at("res://assets/ui/gallery/fonts"):
		var source := "res://assets/ui/gallery/fonts/" + file
		var destination := "res://result/" + file
		var font := load(source) as FontFile
		if font == null or ResourceSaver.save(font, destination) != OK:
			quit(1)
			return
		var original_uid := ResourceLoader.get_resource_uid(source)
		if original_uid != ResourceUID.INVALID_ID and ResourceSaver.set_uid(destination, original_uid) != OK:
			quit(2)
			return
		var restored := load(destination) as FontFile
		if restored == null or restored.data != font.data or restored.get_font_name() != font.get_font_name():
			quit(3)
			return
		print("RESTORED ", file, " ", font.data.size(), " ", font.get_font_name())
	quit()
