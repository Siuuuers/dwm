extends SceneTree

const EXPECTED := {
    "line.Day1.002": "“The tables by the door are in a draught,” she says. “You always complain about your throat when you sit under the vent.”",
    "line.Day1.003": "“And the window light happens to be behind your chair.”",
    "line.Day1.004": "“Someone had to face the glare.”",
    "line.Day1.005": "She holds her phone out at arm's length, then lowers it half an inch without taking the shot."
}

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


	var inputs: Node = bridge._runtime_adapter._dialogic.get_subsystem("Inputs")
	for trial in range(4):
		while not bridge._runtime_adapter.is_current_line_complete() or not bridge.is_current_line_presentation_acknowledged() or inputs.is_input_blocked(): await process_frame
		caption.caption_text.grab_focus()
		await process_frame
		await RenderingServer.frame_post_draw
		var prior: String = bridge._runtime_adapter.current_line_id()
		var expected := "line.Day1.%03d" % (trial+2)
		var start := Time.get_ticks_usec()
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
			if bridge._runtime_adapter.current_line_id()==expected and caption.caption_text.is_visible_in_tree() and caption.caption_text.get_parsed_text()==EXPECTED[expected] and caption.caption_text.visible_characters!=0: break
			if Time.get_ticks_usec()-start>8000000:print("ADVANCE_TIMEOUT ",prior," ",bridge._runtime_adapter.current_line_id()," ",caption.caption_text.get_parsed_text());quit(32);return
		var drawn := Time.get_ticks_usec()
		var first_chars: int=caption.caption_text.visible_characters
		while caption.caption_text.revealing:await RenderingServer.frame_post_draw
		var complete := Time.get_ticks_usec()
		while not bridge._runtime_adapter.is_current_line_complete() or not bridge.is_current_line_presentation_acknowledged() or inputs.is_input_blocked(): await process_frame
		var next_ready := Time.get_ticks_usec()
		var controls: Array=[]
		for name in ["History","Save","Load","Skip","Auto","Next","Settings"]:
			var button: Button=caption.transport_rail.get_node(name)
			controls.append([button.accessibility_name,button.disabled,button.focus_mode])
		var node=root.gui_get_focus_owner()
		print("ADVANCE ",JSON.stringify({"trial":trial,"from":prior,"line":expected,"text":caption.caption_text.get_parsed_text().sha256_text(),"dispatch":dispatched-start,"draw":drawn-start,"ready":next_ready-start,"complete":complete-start,"first_characters":first_chars,"frames":frames,"controls":controls,"focus":str(node.name) if node else "", "revealing":caption.caption_text.revealing}))
	await boot.request_quit()
