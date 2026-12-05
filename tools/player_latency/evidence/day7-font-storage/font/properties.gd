extends SceneTree
func _initialize() -> void:
	var a := load("res://original.res") as FontFile
	var b := load("res://woff.res") as FontFile
	var checked := []
	for info in a.get_property_list():
		var key: String = info.name
		if not (info.usage & PROPERTY_USAGE_STORAGE) or key in ["data","resource_path","resource_scene_unique_id"]: continue
		if a.get(key)!=b.get(key):
			printerr("Property mismatch: ",key)
			quit(2);return
		checked.append(key)
	print("PROPERTIES ",JSON.stringify(checked))
	quit()
