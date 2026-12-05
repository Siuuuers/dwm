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
	var dest := OS.get_environment("TITLE_DESTINATION")
	if dest not in ["settings","login"] or OS.get_environment("XDG_DATA_HOME").is_empty(): quit(2); return
	var boot = root.get_node("ApplicationBootstrap")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var menu: Node
	var entry: Button
	while not is_instance_valid(entry):
		await process_frame
		menu=current_scene
		if boot.title_ready and is_instance_valid(menu) and menu.is_node_ready():
			entry=menu.get_node_or_null("%SettingButton" if dest=="settings" else "%LogInButton")
			if entry!=null and (entry.disabled or not entry.is_visible_in_tree()):entry=null
	await RenderingServer.frame_post_draw
	entry.grab_focus()
	var start := activate()
	while not (menu._setting_host.visible if dest=="settings" else menu._backup_app_host.visible): await process_frame
	var frame := await draw_ms(start)
	var panel: Control = menu._setting_instance if dest=="settings" else menu._backup_app_instance
	if not is_instance_valid(panel) or not panel.is_visible_in_tree() or not menu._title_home.visible: quit(3);return
	if dest=="login" and not menu._login_result.get("ok",false):quit(4);return
	var initial_focus := str(root.gui_get_focus_owner().get_path()) if root.gui_get_focus_owner() else ""
	var ready_at_open: bool=boot.runtime_ready
	menu._title_home.grab_focus()
	start=activate()
	while menu._setting_host.visible or menu._backup_app_host.visible or menu._title_transition: await process_frame
	await RenderingServer.frame_post_draw
	if root.gui_get_focus_owner()!=entry: quit(5);return
	print("DEST ",JSON.stringify({"destination":dest,"open":frame,"runtime_ready_at_open":ready_at_open,"focus":initial_focus,"return_focus":str(entry.get_path())}))
	boot.request_quit()
