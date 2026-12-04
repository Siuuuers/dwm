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
	print("PHASE startup")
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
		action_us=Time.get_ticks_usec()
		print("PHASE new_game")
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
	print("OPEN_US ",Time.get_ticks_usec()-action_us)
	while caption.caption_text.revealing:await process_frame


	var inputs: Node = bridge._runtime_adapter._dialogic.get_subsystem("Inputs")
	print("PHASE reading")
	for trial in range(30):
		while not bridge._runtime_adapter.is_current_line_complete() or not bridge.is_current_line_presentation_acknowledged() or inputs.is_input_blocked(): await process_frame
		caption.caption_text.grab_focus()
		await process_frame
		await RenderingServer.frame_post_draw
		var prior: String = bridge._runtime_adapter.current_line_id()
		var old_text: String = caption.caption_text.get_parsed_text()
		var expected := "line.Day1.%03d" % (trial+2)
		var choice:=OS.get_environment("STORY_CHOICE")
		var deciding:=trial==29
		if deciding:
			if prior!="line.Day1.030" or not current_scene.get_node("SceneControlsLayer/Surface/ThoughtYes").is_visible_in_tree():quit(44);return
			expected="line.Day1.photo.yes.001" if choice=="yes" else "line.Day1.photo.default.001"
			var adapter=preload("res://scripts/narrative/DialogicRuntimeAdapter.gd")
			var entry:=expected.trim_prefix("line.").trim_suffix(".001")
			var path:="res://dialogic/timelines/authored_week/Day1.dtl"
			var strict:=false
			for result:Dictionary in adapter._scene_compile_cache.get(path,{}).get("results",{}).values():
				if result.value.label_nodes.has(entry):strict=true
			print("CACHE ",JSON.stringify([entry,adapter._scene_runtime_programmes.has(entry),strict,adapter._scene_runtime_parsed_sources.has(path)]))
			print("PHASE choice")
		var start := Time.get_ticks_usec()
		if deciding and choice=="yes":
			click(current_scene.get_node("SceneControlsLayer/Surface/ThoughtYes"))
		else:
			for pressed: bool in [true,false]:
				var key := InputEventKey.new()
				key.keycode=KEY_ENTER
				key.physical_keycode=KEY_ENTER
				key.pressed=pressed
				root.push_input(key,true)
		var dispatched := Time.get_ticks_usec()
		var frames := 0
		while true:
			await RenderingServer.frame_post_draw
			frames+=1
			if bridge._runtime_adapter.current_line_id()==expected and caption.caption_text.is_visible_in_tree() and caption.caption_text.get_parsed_text()!=old_text and caption.caption_text.visible_characters!=0: break
			if Time.get_ticks_usec()-start>8000000:print("ADVANCE_TIMEOUT ",prior," ",bridge._runtime_adapter.current_line_id()," ",caption.caption_text.get_parsed_text());quit(32);return
		var drawn := Time.get_ticks_usec()
		while caption.caption_text.revealing:await RenderingServer.frame_post_draw
		var complete := Time.get_ticks_usec()
		var controls: Array=[]
		for name in ["History","Save","Load","Skip","Auto","Next","Settings"]:
			var button: Button=caption.transport_rail.get_node(name)
			controls.append([button.accessibility_name,button.disabled,button.focus_mode])
		var node=root.gui_get_focus_owner()
		print("ADVANCE ",JSON.stringify({"trial":trial,"from":prior,"line":expected,"text":caption.caption_text.get_parsed_text().sha256_text(),"dispatch":dispatched-start,"draw":drawn-start,"complete":complete-start,"frames":frames,"controls":controls,"focus":str(node.name) if node else "", "revealing":caption.caption_text.revealing}))
	var result=root.get_node("GameState").scene_choices.get("Day1.photo")
	if result!=OS.get_environment("STORY_CHOICE"):quit(45);return
	print("RESOLVED ",result)
	await boot.request_quit()
