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

func observe(caption:Node, state:String, day:int, trial:int) -> void:
	var quick=root.get_node("SceneRouter")._production_pause._quick_commands
	var counts:Array=[quick.bench_calls,quick.bench_us,quick.bench_admit] if is_instance_valid(quick) else [0,0,0]
	if state=="covered":
		var pause=root.get_node("SceneRouter")._production_pause
		var samples:Dictionary={}
		var operations:Dictionary={
			"admitted":Callable(quick,"_admitted").bind("save"),
			"source_owned":Callable(quick,"_source_owned"),
			"source":Callable(quick,"_current_source"),
			"controller":Callable(pause,"_quick_input_admitted"),
			"snapshot":Callable(pause.coordinator,"get_state"),
			"surface":Callable(pause.surface,"quick_input_admitted").bind("save")
		}
		if not quick._admitted("save"):quit(20);return
		for key in operations:
			var cb:Callable=operations[key]
			var times:=[]
			for batch in range(5):
				var start:=Time.get_ticks_usec()
				for rep in range(64): cb.call()
				times.append((Time.get_ticks_usec()-start)/64.0)
			samples[key]=times
		print("COST ",JSON.stringify({"day":day,"trial":trial,"us":samples}))
	var frames:int=caption.bench_frame
	var rail:int=caption.bench_rail
	var focus=root.gui_get_focus_owner()
	for f in range(24):await RenderingServer.frame_post_draw
	if is_instance_valid(quick):
		print("QUICK ",JSON.stringify({"state":state,"day":day,"trial":trial,"calls":quick.bench_calls-counts[0],"us":quick.bench_us-counts[1],"admission_us":quick.bench_admit-counts[2]}))
	print("IDLE ",JSON.stringify({"state":state,"day":day,"trial":trial,"frames":caption.bench_frame-frames,"rail":caption.bench_rail-rail,"paused":paused,"can_process":caption.can_process(),"focus":str(focus.name) if focus else "", "focus_stable":root.gui_get_focus_owner()==focus}))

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
		await observe(caption,"reading",7 if day7 else 1,trial)
		var start := Time.get_ticks_usec()
		click(caption.transport_rail.get_node("Save"))
		var dispatch := Time.get_ticks_usec()
		while not pause.surface.is_visible_in_tree() or pause.surface.entered_action != &"backup":await process_frame
		await RenderingServer.frame_post_draw
		var elapsed := Time.get_ticks_usec()-start
		var app=pause.surface._hosts[&"backup"]
		var focus=root.gui_get_focus_owner()
		if focus==null or app.active_mode!="save" or not app._projection_valid:quit(5);return
		await observe(caption,"covered",7 if day7 else 1,trial)
		click(pause.surface._sheet_back)
		while pause.surface.visible:await process_frame
		for f in range(3):await RenderingServer.frame_post_draw
		var restored=root.gui_get_focus_owner()
		if paused or bridge._runtime_adapter.current_line_id()!=line or not caption._save_admitted() or restored==null:quit(6);return
		print("RESTORED ",JSON.stringify({"day":7 if day7 else 1,"trial":trial,"line":line,"focus":str(restored.name),"a11y":restored.accessibility_name}))
	await boot.request_quit()
