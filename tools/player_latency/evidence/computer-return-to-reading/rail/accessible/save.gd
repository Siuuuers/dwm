extends SceneTree

var watch_frames := false
var last_frame_us := 0
var frame_gaps: Array[int] = []

func observe_frame() -> void:
	if watch_frames:
		var now := Time.get_ticks_usec()
		frame_gaps.append(now-last_frame_us)
		last_frame_us=now

func _initialize() -> void:
	process_frame.connect(observe_frame)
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
	var title_us := Time.get_ticks_usec()
	var action_us := title_us
	var slot_us := action_us
	var loader = root.get_node("StartupLoader")
	last_frame_us=action_us
	watch_frames=true
	if day7:
		click(menu.get_node("%LogInButton"))
		while not is_instance_valid(menu._backup_app_instance): await process_frame
		var app = menu._backup_app_instance
		await RenderingServer.frame_post_draw
		click(app.drawer_buttons["slot:1"])
		await RenderingServer.frame_post_draw
		slot_us=Time.get_ticks_usec()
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

	var original_text: String=caption.caption_text.text
	var caption_us := Time.get_ticks_usec()
	var host = current_scene
	var caret: Button = host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer")
	for trial in range(3):
		for frame in 4: await process_frame
		await RenderingServer.frame_post_draw
		var spans := []
		Engine.set_meta("computer_trace",spans)
		var queue_state := {"active":str(loader._active),"pending":loader._pending.duplicate(),"challenge":loader.resources_ready(["res://scripts/ui/SceneChallengePanel.gd"]),"launcher":loader.resources_ready(["res://scenes/desktop/ComputerDesktop.tscn"])}
		var start := Time.get_ticks_usec()
		click(caret)
		var dispatch := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var end := Time.get_ticks_usec()
		if trial==0:
			watch_frames=false
			frame_gaps.append(end-last_frame_us)
			print("JOURNEY ",JSON.stringify({"title_us":title_us,"action_to_caption":caption_us-action_us,"load_to_caption":caption_us-slot_us,"action_to_draw":end-action_us,"load_to_draw":end-slot_us,"caption_to_draw":end-caption_us,"largest_gap":frame_gaps.max(),"queue":queue_state}))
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
		var close_spans := []
		Engine.set_meta("close_spans", close_spans)
		var close_start := Time.get_ticks_usec()
		click(caret)
		var close_dispatch := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var close_draw := Time.get_ticks_usec()
		Engine.remove_meta("close_spans")
		if host.is_computer_open() or bridge._runtime_adapter.current_line_id()!=line or paused or bridge.is_computer_caption_held():quit(25);return
		if not caption.caption_text.is_visible_in_tree() or caption.caption_text.text != original_text:quit(29);return
		var rail_view := {}
		var rail = caption.transport_rail
		for id in ["History","Save","Load","Skip","Auto","Next","Settings"]:
			var control: Button=rail.get_node(id)
			var plate=control.get_theme_stylebox("normal")
			rail_view[id]=[control.text,control.accessibility_name,control.tooltip_text,control.disabled,control.focus_mode,str(control.size),plate.content_margin_top,plate.content_margin_bottom]
		var digest:=HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		var rect: Rect2=rail.get_global_rect()
		digest.update(root.get_texture().get_image().get_region(Rect2i(rect)).get_data())
		print("RAIL ",JSON.stringify({"trial":trial,"hash":digest.finish().hex_encode(),"controls":rail_view}))
		var pref=root.get_node("ProfileManager")
		if pref.get_preference(&"preferences.accessibility.text_size")!=150 or pref.get_preference(&"preferences.accessibility.high_contrast")!=true or pref.get_preference(&"preferences.accessibility.large_targets")!=true:quit(30);return
		var close_focus=root.gui_get_focus_owner()
		print("CLOSE ",JSON.stringify({"trial":trial,"dispatch":close_dispatch-close_start,"draw":close_draw-close_start,"line":line,"focus":str(close_focus.name) if close_focus else "", "caption":original_text.sha256_text(),"spans":close_spans}))
	await boot.request_quit()
