extends SceneTree

const EXPECTED := {
    "line.Day1.002": "“The tables by the door are in a draught,” she says. “You always complain about your throat when you sit under the vent.”",
    "line.Day1.003": "“And the window light happens to be behind your chair.”",
    "line.Day1.004": "“Someone had to face the glare.”",
    "line.Day1.005": "She holds her phone out at arm's length, then lowers it half an inch without taking the shot.",
    "line.Day1.006": "“Wait. Your left collar is turned under,” she says. “Don't move.”",
    "line.Day1.007": "Her free hand reaches across the corner of the table. Two cool fingers slip beneath the lapel of my blouse, smooth the linen flat against the collarbone, and withdraw before the cloth can warm them.",
    "line.Day1.008": "The chair legs scrape half an inch closer until both faces fit inside the screen.",
    "line.Day1.009": "“Not that expression,” she says.",
    "line.Day1.010": "“It's my expression.”",
    "line.Day1.011": "“It's the one you save for university circulars.”",
    "line.Day1.012": "A slight widening of the mouth.",
    "line.Day1.013": "“Worse.”"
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

func capture_matches(bridge: Node, expected: Dictionary) -> bool:
	return expected == bridge.capture_current_line_presentation_frontier()

func compare_matches(bridge: Node, expected: Dictionary) -> bool:
	if bridge.has_reading_session() and bridge._reading_session.family == "scene" and bridge._reading_session.boundary == "control":
		return expected == bridge.project_scene_optional_frontier(false)
	return expected == bridge._line_presentation_context({},false)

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


	var previous: Dictionary = bridge.capture_current_line_presentation_frontier()
	var inputs: Node = bridge._runtime_adapter._dialogic.get_subsystem("Inputs")
	for trial in range(EXPECTED.size()):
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
		var last_draw := drawn
		var largest_gap := 0
		var reveal_frames := 0
		while caption.caption_text.revealing:
			await RenderingServer.frame_post_draw
			var tick := Time.get_ticks_usec()
			largest_gap = maxi(largest_gap,tick-last_draw)
			last_draw=tick
			reveal_frames+=1
		var complete := Time.get_ticks_usec()
		while not bridge._runtime_adapter.is_current_line_complete() or not bridge.is_current_line_presentation_acknowledged() or inputs.is_input_blocked(): await process_frame
		var next_ready := Time.get_ticks_usec()
		var adapter = bridge._runtime_adapter
		var presented: Dictionary = caption._presented_line
		var current: Dictionary = bridge._line_presentation_context({},false)
		if not current.get("ok",false) or previous==current or presented!=current or not caption._presented_line_admitted():
			print("FRONTIER_MISMATCH ",expected)
			quit(33)
			return
		var altered := presented.duplicate(true)
		altered.value.frontier.value.event_index += 1
		for sample:Dictionary in [presented, previous, altered, {}]:
			var valid := is_same(sample,presented)
			if capture_matches(bridge,sample)!=valid or compare_matches(bridge,sample)!=valid:
				print("COMPARISON_MISMATCH ",expected)
				quit(34)
				return
		previous=presented
		var measurements := {"snapshot":[],"direct":[]}
		for batch in range(8):
			var order := ["snapshot","direct"]
			if (batch+trial)%2:order.reverse()
			for mode:String in order:
				var cb := Callable(self,"capture_matches" if mode=="snapshot" else "compare_matches").bind(bridge,presented)
				var begin:=Time.get_ticks_usec()
				for rep in range(48):
					if not cb.call():quit(35);return
				measurements[mode].append((Time.get_ticks_usec()-begin)/48.0)
		print("COMPARE ",JSON.stringify({"line":expected,"us":measurements}))
	await boot.request_quit()
