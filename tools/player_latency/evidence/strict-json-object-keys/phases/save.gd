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
	var begin := Time.get_ticks_usec()
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var boot = root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready: await process_frame
	var menu = current_scene
	await RenderingServer.frame_post_draw
	var load_start := 0
	if day7:
		print("AT_TITLE ", JSON.stringify([StrictJson.calls,StrictJson.micros,Time.get_ticks_usec()-begin]))
		var title_calls := StrictJson.calls
		var title_us := StrictJson.micros
		var login := Time.get_ticks_usec()
		click(menu.get_node("%LogInButton"))
		while not is_instance_valid(menu._backup_app_instance): await process_frame
		var app = menu._backup_app_instance
		await RenderingServer.frame_post_draw
		print("DRAWER ",JSON.stringify([StrictJson.calls-title_calls,StrictJson.micros-title_us,Time.get_ticks_usec()-login]))
		var drawer_calls := StrictJson.calls
		var drawer_us := StrictJson.micros
		var selected := Time.get_ticks_usec()
		click(app.drawer_buttons["slot:1"])
		await RenderingServer.frame_post_draw
		print("SELECT ",JSON.stringify([StrictJson.calls-drawer_calls,StrictJson.micros-drawer_us,Time.get_ticks_usec()-selected]))
		StrictJson.micros=0
		StrictJson.calls=0
		load_start=Time.get_ticks_usec()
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
	await RenderingServer.frame_post_draw
	print("PARSER_SHARE ",JSON.stringify([StrictJson.calls,StrictJson.micros,Time.get_ticks_usec()-load_start]))
	print("RESTORE ", JSON.stringify([line,Time.get_ticks_usec()-load_start,caption.caption_text.accessibility_name]))
	while caption.caption_text.revealing:await process_frame

	print("ROUTE_DONE")
	await boot.request_quit()
