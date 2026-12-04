extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func click(button: Control) -> void:
	var point := button.get_global_transform_with_canvas()*(button.size/2.0)
	var motion := InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=point
		event.global_position=point
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		root.push_input(event,true)

func run() -> void:
	if OS.get_environment("XDG_DATA_HOME").is_empty() and OS.get_environment("APPDATA").is_empty(): quit(2);return
	var day7 := OS.get_environment("HISTORY_DAY")=="7"
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var boot = root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready: await process_frame
	var menu = current_scene
	await RenderingServer.frame_post_draw
	if day7:
		click(menu.get_node("%LogInButton"))
		while not is_instance_valid(menu._backup_app_instance): await process_frame
		var app = menu._backup_app_instance
		await RenderingServer.frame_post_draw
		click(app.drawer_buttons["slot:1"])
		await RenderingServer.frame_post_draw
		click(app.action_buttons["load"])
		await RenderingServer.frame_post_draw
		if is_instance_valid(app) and is_instance_valid(app.confirmation):click(app.confirmation.confirm_button)
	else:
		click(menu.get_node("%NewAccButton"))
		while is_instance_valid(menu) and current_scene==menu:
			if is_instance_valid(menu._confirmation) and not menu._title_transition:click(menu._confirmation.confirm_button)
			await process_frame
	var bridge = root.get_node("DialogicBridge")
	var caption
	while not is_instance_valid(caption) or not caption._history_admitted():
		await process_frame
		var pause = root.get_node("SceneRouter")._production_pause
		if is_instance_valid(pause):caption=pause._find_caption(root)
	var line: String=bridge._runtime_adapter.current_line_id()
	if not line.begins_with("line.Day%d." % (7 if day7 else 1)): print("WRONG ",line);quit(4);return
	while caption.caption_text.revealing:await process_frame

	var pause=root.get_node("SceneRouter")._production_pause

	for frame in 4: await process_frame
	click(caption.transport_rail.get_node("Save"))
	while not pause.surface.visible or pause.surface.entered_action != &"backup":await process_frame
	var app=pause.surface._hosts[&"backup"]
	for slot in range(2,8):
		var key="slot:"+str(slot)
		await RenderingServer.frame_post_draw
		click(app.drawer_buttons[key])
		await RenderingServer.frame_post_draw
		if app.selected_locator!=key or app._records[key].state!="empty" or app.action_buttons["save"].disabled: quit(10);return
		click(app.action_buttons["save"])
		await process_frame
		if is_instance_valid(app.confirmation):
			await RenderingServer.frame_post_draw
			click(app.confirmation.confirm_button)
		while app._in_operation:await process_frame
		await RenderingServer.frame_post_draw
		if not app.last_result.get("ok",false) or app._records[key].state!="occupied":quit(11);return
		print("FILLED ",key)
	click(pause.surface._sheet_back)
	while pause.surface.visible:await process_frame
	if bridge._runtime_adapter.current_line_id()!=line:quit(12);return
	await boot.request_quit()
