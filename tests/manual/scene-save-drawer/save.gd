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
			if not sample_lookup(pause,caption,"drawer_open"):quit(13);return
			var reference: Dictionary=app._port.get_projection()
			if not reference.ok:quit(10);return
			var samples: Array[int]=[]
			for iteration in range(12):
				var tick:=Time.get_ticks_usec()
				var projected: Dictionary=app._port.get_projection()
				samples.append(Time.get_ticks_usec()-tick)
				if projected!=reference:quit(11);return
			print("LOOKUP ",JSON.stringify({"day":7 if day7 else 1,"samples_us":samples,"labels":actions}))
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
	if not sample_lookup(pause,caption,"reading"):quit(14);return
	await boot.request_quit()

func sample_lookup(pause: Node, caption: Node, stage: String) -> bool:
	var seen := []
	for mode in ["visible","recovery_absent","recovery_present"]:
		var original: Dictionary = caption._reading_recovery
		if not original.is_empty():return false
		if mode=="recovery_present":caption._reading_recovery={"probe":true}
		var result = pause._find_caption(root,mode!="visible")
		var matches: bool = result==caption
		if result!=null and not matches:return false
		var times := []
		for block in 5:
			var tick := Time.get_ticks_usec()
			for rep in 50:
				if pause._find_caption(root,mode!="visible")!=result:return false
			times.append((Time.get_ticks_usec()-tick)/50.0)
		caption._reading_recovery=original
		seen.append([mode,matches,times])
	print("LOOKUP_CAPTION ",JSON.stringify([stage,seen]))
	return true
