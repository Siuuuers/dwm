extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func activate() -> int:
	var t := Time.get_ticks_usec()
	for down: bool in [true,false]:
		var k := InputEventKey.new()
		k.keycode = KEY_ENTER
		k.physical_keycode = KEY_ENTER
		k.pressed = down
		root.push_input(k,true)
	return t

func draw_ms(start: int) -> float:
	await RenderingServer.frame_post_draw
	return (Time.get_ticks_usec()-start)/1000.0

func run() -> void:
	var loc := OS.get_environment("TEST_LOCALE")
	if loc not in ["en","ja"] or OS.get_environment("XDG_DATA_HOME").is_empty(): quit(2); return
	var boot = root.get_node("ApplicationBootstrap")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var menu: Node
	var entry: Button
	while not is_instance_valid(entry):
		await process_frame
		menu=current_scene
		if boot.title_ready and is_instance_valid(menu) and menu.is_node_ready():
			entry=menu.get_node_or_null("%GalleryButton")
			if entry!=null and (entry.disabled or not entry.is_visible_in_tree()):entry=null
	await RenderingServer.frame_post_draw
	var title_time := Time.get_ticks_usec()
	entry.grab_focus()
	var start := activate()
	var first_dispatch := (Time.get_ticks_usec()-start)/1000.0
	while not is_instance_valid(menu._gallery_instance) or not menu._gallery_host.visible: await process_frame
	var opened := await draw_ms(start)
	var runtime_at_open: bool = boot.runtime_ready
	var title_to_open := (Time.get_ticks_usec()-title_time)/1000.0
	var gal: Control=menu._gallery_instance
	if runtime_at_open or gal._replay_owner!=null: quit(21); return
	var mode := OS.get_environment("DEPARTURE_CASE")
	if mode == "quit":
		var loader := root.get_node("StartupLoader")
		await boot.request_quit()
		if loader._phase!=&"closing" or not loader._active.is_empty(): quit(22); return
	else:
		menu._title_home.grab_focus()
		activate()
		await RenderingServer.frame_post_draw
		if menu._gallery_host.visible or root.gui_get_focus_owner()!=entry: quit(23); return
		while not boot.runtime_ready: await process_frame
		await process_frame
		if menu._gallery_host.visible or gal._replay_owner==null or root.gui_get_focus_owner()!=entry: quit(24); return
		await boot.request_quit()
	print("DEPARTURE ",mode)
