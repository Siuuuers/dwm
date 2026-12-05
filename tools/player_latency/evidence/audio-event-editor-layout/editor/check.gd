@tool
extends EditorPlugin

func _enter_tree() -> void:
	call_deferred("check_layout")

func canonical(value: Variant, event: Resource) -> Variant:
	if value is Dictionary:
		var result := {}
		for key in value:
			result[str(key)] = canonical(value[key],event)
		return result
	if value is Array:
		var result := []
		for item in value:
			result.append(canonical(item,event))
		return result
	if value is Callable:
		var owner: Object = value.get_object()
		var id := "event" if owner == event else ""
		if owner is Script:
			id = owner.resource_path
		elif id.is_empty() and owner != null:
			id = owner.get_class()
		return ["callable",id,str(value.get_method()),value.is_valid()]
	if value is Texture2D:
		var img: Image = value.get_image()
		var hash_context := HashingContext.new()
		hash_context.start(HashingContext.HASH_SHA256)
		hash_context.update(img.get_data())
		return ["texture",img.get_width(),img.get_height(),hash_context.finish().hex_encode()]
	return value

func check_layout() -> void:
	if not Engine.is_editor_hint(): get_tree().quit(1);return
	var script: Script = load("res://addons/dialogic/Modules/Audio/event_audio.gd")
	for index in 3:
		var event = script.new()
		event.editor_node = EditorInterface.get_base_control()
		event.channel_name = "music" if index else ""
		event.file_path = "res://example.ogg" if index == 2 else ""
		var first: Array = canonical(event.get_event_editor_info(),event)
		var second: Array = canonical(event.get_event_editor_info(),event)
		if first != second or first.size()<12:
			get_tree().quit(2)
			return
		print("EDITOR_FIELDS ",JSON.stringify([index, first], "", true))
	print("EDITOR_COMPLETE")
	get_tree().quit()
