@tool
class_name DialogicCharacterFormatSaver
extends ResourceFormatSaver


func _get_recognized_extensions(_resource: Resource) -> PackedStringArray:
	return PackedStringArray(["dch"])


## Return true if this resource should be loaded as a DialogicCharacter
func _recognize(resource: Resource) -> bool:
	if resource == null or resource.get_script() == null: return false
	return is_instance_of(resource, load("res://addons/dialogic/Resources/character.gd"))


## Save the resource
func _save(resource: Resource, path: String = '', _flags: int = 0) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)

	if not file:
		# For now, just let editor know that for some reason you can't
		# read the file.
		print("[Dialogic] Error opening file:", FileAccess.get_open_error())
		return FileAccess.get_open_error()

	var result := var_to_str(inst_to_dict(resource))
	file.store_string(result)
#	print('[Dialogic] Saved character "' , path, '"')
	return OK
