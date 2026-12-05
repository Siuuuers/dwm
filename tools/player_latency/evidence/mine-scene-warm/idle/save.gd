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
	print("MEMORY ",JSON.stringify(["title",Performance.get_monitor(Performance.MEMORY_STATIC),Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)]))
	var load_pressed := 0
	if day7:
		click(menu.get_node("%LogInButton"))
		while not is_instance_valid(menu._backup_app_instance): await process_frame
		var app = menu._backup_app_instance
		await RenderingServer.frame_post_draw
		click(app.drawer_buttons["slot:1"])
		await RenderingServer.frame_post_draw
		load_pressed = Time.get_ticks_usec()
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

	print("LOAD_US ", Time.get_ticks_usec()-load_pressed)
	var host = current_scene
	var caret: Button = host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer")
	for trial in range(3):
		for frame in 4: await process_frame
		await RenderingServer.frame_post_draw
		var spans := []
		Engine.set_meta("computer_trace",spans)
		if trial==0:
			var resources := {}
			for path: String in boot.BACKGROUND_RESOURCES:
				resources[path.get_file()] = root.get_node("StartupLoader").resources_ready([path])
			print("WARM ",JSON.stringify(resources))
		var start := Time.get_ticks_usec()
		click(caret)
		var dispatch := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var end := Time.get_ticks_usec()
		if trial==0:
			print("LOAD_AND_PANEL_US ", end-load_pressed)
			print("MEMORY ",JSON.stringify(["challenge",Performance.get_monitor(Performance.MEMORY_STATIC),Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)]))
		Engine.remove_meta("computer_trace")
		var desktop = host.get_computer_mount().get_node_or_null("SceneComputerDesktop")
		var panel = host.get_challenge_mount().get_node_or_null("SceneChallengePanel")
		var names := []
		var surface := ""
		var extra := {}
		if not host.is_computer_open():quit(23);return
		if desktop != null and desktop.is_visible_in_tree() and desktop.contacts_button.is_visible_in_tree():
			surface="launcher"
			for button in desktop.launcher_buttons.values():
				if button.is_visible_in_tree():names.append(button.accessibility_name)
			if names.size()!=6:quit(26);return
		elif panel != null and panel.is_visible_in_tree():
			surface="challenge"
			extra={"phase":panel.public_view.get("phase"),"keys":panel.public_view.keys(),"home":panel.home_button.accessibility_name}
			if panel.public_view.is_empty():quit(27);return
			var image_region := root.get_texture().get_image().get_region(Rect2i(420,130,550,360))
			var ctx := HashingContext.new()
			ctx.start(HashingContext.HASH_SHA256)
			ctx.update(image_region.get_data())
			extra["pixels"]=ctx.finish().hex_encode()
		else:
			print("MISSING SURFACE ", desktop, panel)
			quit(24);return
		var focus=root.gui_get_focus_owner()
		print("COMPUTER ",JSON.stringify({"trial":trial,"dispatch":dispatch-start,"draw":end-start,"line":line,"surface":surface,"focus":str(focus.name) if focus else "","launchers":names,"spans":spans,"detail":extra}))
		click(caret)
		await RenderingServer.frame_post_draw
		if host.is_computer_open() or bridge._runtime_adapter.current_line_id()!=line or paused:quit(25);return
	print("OUTCOME ", JSON.stringify([bridge._runtime_adapter.current_line_id(), caption.caption_text.get_parsed_text().sha256_text(), caption._history_admitted()]))
	var loader:=root.get_node("StartupLoader")
	var deadline:=Time.get_ticks_msec()+15000
	for frame in 12: await process_frame
	while not str(loader._active).is_empty() or not loader._pending.is_empty():
		if Time.get_ticks_msec()>=deadline:quit(40);return
		await process_frame
	await RenderingServer.frame_post_draw
	print("IDLE_MEMORY ",JSON.stringify([loader.resources_ready(["res://scenes/apps/MinesweeperApp.tscn"]),Performance.get_monitor(Performance.MEMORY_STATIC),Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)]))
	await boot.request_quit()
