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
		var actions := {}
		for key in app.drawer_buttons:
			var button=app.drawer_buttons[key]
			actions[key]=[button.accessibility_name,app._records[key].state,app._records[key].actions]
		var hash_ctx:=HashingContext.new()
		hash_ctx.start(HashingContext.HASH_SHA256)
		hash_ctx.update(root.get_texture().get_image().get_region(Rect2i(250,110,740,460)).get_data())
		var top:=hash_ctx.finish().hex_encode()
		print("DRAWER ",JSON.stringify({"day":7 if day7 else 1,"trial":trial,"line":line,"labels":actions,"focus":str(focus.name),"pixels":top,"dispatch_ms":(dispatch-start)/1000.0,"open_ms":elapsed/1000.0}))
		if trial==3:
			var file_path:=ProjectSettings.globalize_path("user://saves/slot_7.json")
			var original:=FileAccess.get_file_as_bytes(file_path)
			var original_text:=original.get_string_from_utf8()
			var changed:=original_text.replace('"hhmm":"10:21","unix_seconds":1796379717', '"hhmm":"11:21","unix_seconds":1796383317')
			if original_text==changed:quit(20);return
			var scenarios: Array = [
				["changed", changed, "occupied", "11:21", true],
				["corrupt","{","unavailable",null,false],
				["future",'{"schema_version":999}',"unavailable",null,false],
				["removed",null,"empty",null,false],
				["restored",original_text,"occupied","10:21",true]
			]
			for scenario: Array in scenarios:
				if scenario[1]==null:
					if DirAccess.remove_absolute(file_path)!=OK:quit(21);return
				else:
					var file:=FileAccess.open(file_path,FileAccess.WRITE)
					if file==null:quit(22);return
					file.store_string(scenario[1])
					file.close()
				var refreshed: Dictionary=app.refresh_view()
				await RenderingServer.frame_post_draw
				var row: Dictionary=app._records["slot:7"]
				if not refreshed.ok or row.state!=scenario[2] or row.saved_time!=scenario[3] or row.actions.load!=scenario[4]:print("BAD EDIT ",row);quit(23);return
				print("EDIT ",JSON.stringify([scenario[0],row.state,row.saved_time,row.actions,app.drawer_buttons["slot:7"].accessibility_name]))
			if FileAccess.get_file_as_bytes(file_path)!=original:quit(24);return
		if OS.has_environment("DRAWER_UIA"):
			var expected: Array[String]=[]
			for key in app.drawer_buttons:expected.append(app.drawer_buttons[key].accessibility_name)
			var path:=OS.get_environment("DRAWER_UIA").path_join(str(trial)+".json")
			var notice:=FileAccess.open(path+".tmp",FileAccess.WRITE)
			notice.store_string(JSON.stringify({"pid":OS.get_process_id(),"back":pause.surface._sheet_back.accessibility_name,"expected":expected}))
			notice.close()
			if DirAccess.rename_absolute(path+".tmp",path)!=OK:quit(8);return
		else:
			click(pause.surface._sheet_back)
		while pause.surface.visible:await process_frame
		if paused or bridge._runtime_adapter.current_line_id()!=line:quit(6);return
	await boot.request_quit()
