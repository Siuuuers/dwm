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
	var load_start := 0
	if day7:
		click(menu.get_node("%LogInButton"))
		while not is_instance_valid(menu._backup_app_instance): await process_frame
		var app = menu._backup_app_instance
		await RenderingServer.frame_post_draw
		click(app.drawer_buttons["slot:1"])
		await RenderingServer.frame_post_draw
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
	print("RESTORE ", JSON.stringify([line,Time.get_ticks_usec()-load_start,caption.caption_text.accessibility_name]))
	while caption.caption_text.revealing:await process_frame

	var parser = ResourceLoader.load("res://scripts/validation/StrictJson.gd")
	var dir := OS.get_environment("JSON_CASES")
	for name in ["profile","slot","issuer"]:
		var source := FileAccess.get_file_as_string(dir.path_join(name+".json"))
		if source.is_empty(): quit(2); return
		var digest := ""
		var samples := []
		for i in 13:
			var start := Time.get_ticks_usec()
			var result: Dictionary = parser.parse_object(source,true)
			var elapsed := Time.get_ticks_usec()-start
			if not result.ok or not result.value.is_read_only(): quit(3); return
			var hashed := JSON.stringify(result.value,"",true,true).sha256_text()
			if i > 0:
				if hashed != digest: quit(4);return
				samples.append(elapsed)
			digest=hashed
		print("DOC ", JSON.stringify([name,source.sha256_text(),source.length(),digest,samples]))
	print("ROUTE_DONE")
	await boot.request_quit()
