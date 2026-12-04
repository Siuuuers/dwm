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
	while loader._active!="res://autoload/DialogicBridge.gd":
		await process_frame
	var paths: Array[String] = [loader._active]
	if OS.get_environment("PROTOTYPE")=="overlap":
		if loader._prefetched_runtime!="res://autoload/GameState.gd":quit(17);return
		paths.append(loader._prefetched_runtime)
	var statuses: Array[int]=[]
	for path in paths:statuses.append(ResourceLoader.load_threaded_get_status(path))
	print("QUIT_DURING_LOAD ",JSON.stringify([paths,statuses,boot.runtime_ready]))
	if boot.runtime_ready or ResourceLoader.THREAD_LOAD_IN_PROGRESS not in statuses:quit(18);return
	await boot.request_quit()
	if loader._phase!=&"closing" or not loader._active.is_empty():quit(19);return
	if OS.get_environment("PROTOTYPE")=="overlap" and not loader._prefetched_runtime.is_empty():quit(20);return
	for path in paths:
		if not loader._loaded.has(path):quit(21);return
	print("DRAINED ",JSON.stringify(paths))
