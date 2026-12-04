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

	var host = current_scene
	var caret: Button = host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer")
	var reached:=Time.get_ticks_usec()
	var loader=root.get_node("StartupLoader")
	var panel_path: String="res://scripts/ui/SceneChallengePanel.gd"
	var sheet_path: String="res://scripts/ui/minesweeper/MinesweeperInformationSheet.gd"
	var condition:=OS.get_environment("PACING")
	var initial_active:String=loader._active
	var initial_pending:Array=loader._pending.duplicate()
	if condition=="settled":
		while not loader.resources_ready([panel_path]):
			if loader.resources_failed([panel_path]) or Time.get_ticks_usec()-reached>15000000:quit(41);return
			await process_frame
	for trial in range(3):
		for frame in 4: await process_frame
		await RenderingServer.frame_post_draw
		var spans := []
		Engine.set_meta("computer_trace",spans)
		var queue_info: Dictionary={"at_caption":initial_active,"queued_at_caption":initial_pending,"at_click":str(loader._active),"queued_at_click":loader._pending.duplicate(),"ready":loader.resources_ready([panel_path]),"panel_cached":ResourceLoader.has_cached(panel_path),"sheet_cached":ResourceLoader.has_cached(sheet_path)}
		var start := Time.get_ticks_usec()
		click(caret)
		var dispatch := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var end := Time.get_ticks_usec()
		if trial==0:
			queue_info["wait_us"]=start-reached
			queue_info["caption_to_board_us"]=end-reached
			print("PACING ",JSON.stringify(queue_info))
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
		else:
			print("MISSING SURFACE ", desktop, panel)
			quit(24);return
		if surface=="challenge":
			var view: Dictionary=panel.public_view
			var board: Dictionary=view.board
			var hash_ctx:=HashingContext.new()
			hash_ctx.start(HashingContext.HASH_SHA256)
			hash_ctx.update(root.get_texture().get_image().get_region(Rect2i(320,160,640,350)).get_data())
			extra={"host":view.host,"phase":view.phase,"revision":view.revision,"actions":view.actions,"board":JSON.stringify(board).sha256_text(),"cells":board.cells.size(),"screen":hash_ctx.finish().hex_encode(),"home":panel.home_button.accessibility_name,"flag":panel.dock.buttons.flag.accessibility_name,"rules":panel.dock.buttons.rules.accessibility_name,"focused_cell":panel.worksheet.grid.focused_index}
		var focus=root.gui_get_focus_owner()
		print("COMPUTER ",JSON.stringify({"trial":trial,"dispatch":dispatch-start,"draw":end-start,"line":line,"surface":surface,"focus":str(focus.name) if focus else "","launchers":names,"spans":spans,"detail":extra}))
		var rules: Button = panel.dock.buttons.rules
		if rules.disabled:print("RULES_DISABLED");quit(28);return
		for frame in 3: await process_frame
		await RenderingServer.frame_post_draw
		var rules_start:=Time.get_ticks_usec()
		click(rules)
		var rules_dispatch:=Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var rules_end:=Time.get_ticks_usec()
		var sheet=panel.worksheet.information_sheet
		if sheet==null or not sheet.is_visible_in_tree() or root.gui_get_focus_owner()!=sheet.rows[0]:print("RULES_MISSING");quit(29);return
		var row_names: Array=[]
		for row in sheet.rows:row_names.append(row.accessibility_name)
		var ctx:=HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(root.get_texture().get_image().get_region(Rect2i(320,160,640,350)).get_data())
		print("RULES ",JSON.stringify({"trial":trial,"dispatch":rules_dispatch-rules_start,"draw":rules_end-rules_start,"rows":row_names,"screen":ctx.finish().hex_encode(),"return_name":sheet.return_button.accessibility_name}))
		click(sheet.return_button)
		await RenderingServer.frame_post_draw
		if panel.worksheet.information_sheet!=null or root.gui_get_focus_owner()!=rules or JSON.stringify(panel.public_view.board).sha256_text()!=extra.board:print("RULES_RETURN");quit(30);return
		click(caret)
		await RenderingServer.frame_post_draw
		if host.is_computer_open() or bridge._runtime_adapter.current_line_id()!=line or paused:quit(25);return
	await boot.request_quit()
