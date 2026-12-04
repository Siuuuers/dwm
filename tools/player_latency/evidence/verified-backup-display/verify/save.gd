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
	for trial in range(4):
		for frame in 4:await process_frame
		while not caption._save_admitted():await process_frame
		await RenderingServer.frame_post_draw
		var start := Time.get_ticks_usec()
		click(caption.transport_rail.get_node("Save"))
		var dispatch := Time.get_ticks_usec()
		while not pause.surface.is_visible_in_tree() or pause.surface.entered_action != &"backup":await process_frame
		await RenderingServer.frame_post_draw
		var elapsed := Time.get_ticks_usec()-start
		var app=pause.surface._hosts[&"backup"]
		var focus=root.gui_get_focus_owner()
		if focus==null or app.active_mode!="save" or not app._projection_valid:quit(5);return
		var count:=int(OS.get_environment("SLOT_COUNT"))
		var slots:=[]
		for n in range(1,8):
			var locator:="slot:%d"%n
			var record:Dictionary=app._records[locator]
			var expected:="occupied" if n<=count else "empty"
			if record.state!=expected:print("WRONG_SLOT ",locator,record);quit(51);return
			slots.append([record.state,app.drawer_buttons[locator].accessibility_name])
		print("DRAWER ",JSON.stringify({"slots":slots,"count":count,"trial":trial,"draw":elapsed,"dispatch":dispatch-start}))
		var quick=pause._quick_commands
		var selected:String=app.selected_locator
		var held:Dictionary=pause._handle.duplicate(true)
		var before:=Time.get_ticks_usec()
		for pressed in [true,false]:
			var key:=InputEventKey.new()
			key.keycode=KEY_F5
			key.physical_keycode=KEY_F5
			key.pressed=pressed
			root.push_input(key,true)
		var dispatched:=Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		while not quick.edge.is_visible_in_tree() or quick.edge.key != &"saved":
			if Time.get_ticks_usec()-before>5000000:print("SAVE_TIMEOUT ",quick.last_result);quit(21);return
			await RenderingServer.frame_post_draw
		var drawn:=Time.get_ticks_usec()
		var path:="user://saves/quicksave.json"
		var save=JSON.parse_string(FileAccess.get_file_as_string(path))
		if not save is Dictionary or save.is_empty() or not quick.last_result.ok or not paused or held!=pause._handle or app.selected_locator!=selected or focus!=root.gui_get_focus_owner():
			print("SAVE_INVALID ",path," ",quick.last_result);quit(22);return
		print("SAVE ",JSON.stringify({"trial":trial,"day":7 if day7 else 1,"line":line,"dispatch":dispatched-before,"draw":drawn-before,"focus":str(focus.name),"selected":selected,"status":quick.edge.text,"accessible":quick.edge.accessibility_name,"bytes":FileAccess.get_file_as_bytes(path).size(),"keys":save.keys()}))
		var original:=FileAccess.get_file_as_bytes(path)
		var shown:String=app.drawer_buttons["quick"].accessibility_name
		if not shown.contains(save.saved_time.hhmm):quit(64);return
		var normalized:Dictionary=save.duplicate(true)
		normalized.erase("saved_time")
		print("DOCUMENT ",JSON.stringify(normalized).sha256_text())
		var alternate:Dictionary=save.duplicate(true)
		alternate.saved_time.unix_seconds=int(alternate.saved_time.unix_seconds)+3600
		var clock:=Time.get_datetime_dict_from_unix_time(int(alternate.saved_time.unix_seconds)+int(alternate.saved_time.utc_offset_minutes)*60)
		alternate.saved_time.hhmm="%02d:%02d"%[clock.hour,clock.minute]
		for replacement: String in ["invalid","valid","restore"]:
			var file:=FileAccess.open(path, FileAccess.WRITE)
			if replacement=="invalid":file.store_string("{}")
			elif replacement=="valid":file.store_string(JSON.stringify(alternate))
			else:file.store_buffer(original)
			file.close()
			var refresh:Dictionary=app.refresh_view()
			var r:Dictionary=app._records["quick"]
			var label:String=app.drawer_buttons["quick"].accessibility_name
			if not refresh.ok or bool(r.actions.load)!=(replacement!="invalid"):quit(65);return
			if replacement=="invalid" and r.state!="unavailable":quit(66);return
			if replacement=="valid" and not label.contains(alternate.saved_time.hhmm):quit(67);return
			if replacement=="restore" and label!=shown:quit(68);return
			print("REVISION ",replacement," ",r.state," ",r.actions.load)
		click(pause.surface._sheet_back)
		while pause.surface.visible:await process_frame
		for f in range(3):await RenderingServer.frame_post_draw
		var restored=root.gui_get_focus_owner()
		if paused or bridge._runtime_adapter.current_line_id()!=line or not caption._save_admitted() or restored==null:quit(6);return
		print("RESTORED ",JSON.stringify({"day":7 if day7 else 1,"trial":trial,"line":line,"focus":str(restored.name),"a11y":restored.accessibility_name}))
	await boot.request_quit()
