extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var boot := root.get_node("ApplicationBootstrap")
	var loader := root.get_node("StartupLoader")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var menu: Node
	var button: Button
	while not is_instance_valid(button):
		await process_frame
		menu=current_scene
		if boot.title_ready and is_instance_valid(menu) and menu.is_node_ready():
			button=menu.get_node_or_null("%GalleryButton")
			if button!=null and (button.disabled or not button.is_visible_in_tree()):button=null
	await RenderingServer.frame_post_draw
	button.grab_focus()
	for down: bool in [true,false]:
		var key := InputEventKey.new()
		key.keycode=KEY_ENTER
		key.physical_keycode=KEY_ENTER
		key.pressed=down
		root.push_input(key,true)
	var status := ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	var path := ""
	while path.is_empty():
		await process_frame
		var current: String = loader._active
		if current.begins_with("res://addons/dialogic/Modules/") and current.get_file().begins_with("event_"):
			status = ResourceLoader.load_threaded_get_status(current)
			if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: path=current
	if boot.runtime_ready: quit(17);return
	await boot.request_quit()
	if loader._phase!=&"closing" or not loader._active.is_empty() or not loader._loaded.has(path): quit(18);return
	print("QUIT_EVENT ",JSON.stringify([path,status]))
