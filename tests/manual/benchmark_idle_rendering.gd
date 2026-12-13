extends SceneTree

var _draws := 0
var _pre_draw_us := 0
var _post_draw_us := 0
var _pending_caption: RichTextLabel
var _first_draw_ratio := -1.0

func _initialize() -> void:
	var data := OS.get_environment("XDG_DATA_HOME").simplify_path()
	var sandbox := ProjectSettings.globalize_path("res://.godot/phase2r_tests").simplify_path()
	var user := ProjectSettings.globalize_path("user://").simplify_path()
	if OS.get_name() != "Linux" or DisplayServer.get_name() == "headless" \
			or not data.begins_with(sandbox + "/") or not user.begins_with(data + "/") \
			or FileAccess.file_exists("user://profile.json") or DirAccess.dir_exists_absolute("user://saves"):
		push_error("Use a fresh XDG_DATA_HOME under .godot/phase2r_tests on a Linux display")
		quit(2)
		return
	create_timer(210.0).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var bootstrap := root.get_node("ApplicationBootstrap")
	while not bootstrap.get_startup_state().get("ready", false): await process_frame
	var profile := root.get_node("ProfileManager")
	var speed := OS.get_environment("DWM_REVEAL_SPEED")
	if speed.is_empty(): speed = "instant"
	if not profile.set_preference(&"preferences.reading.reveal_speed", speed).ok:
		quit(1)
		return
	RenderingServer.frame_pre_draw.connect(func():
		_pre_draw_us = Time.get_ticks_usec()
		if is_instance_valid(_pending_caption):
			_first_draw_ratio = _pending_caption.visible_ratio if _pending_caption.is_visible_in_tree() else 0.0
			_pending_caption = null
	)
	RenderingServer.frame_post_draw.connect(func():
		_post_draw_us = Time.get_ticks_usec()
		_draws += 1
	)
	print("LOW_PROCESSOR ", OS.low_processor_usage_mode, " ", OS.low_processor_usage_mode_sleep_usec)
	await _observe("title")
	var button: Button = current_scene.get_node("%NewAccButton")
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	var bridge := root.get_node("DialogicBridge")
	while not bridge.is_current_line_presentation_acknowledged(): await process_frame
	while not bridge._runtime_adapter.is_current_line_complete(): await process_frame
	await _observe("caption")
	if not profile.has_displayed_artwork("picture1") or not profile.has_displayed_artwork("picture2"):
		push_error("Missing first scene artwork discoveries")
		quit(1)
		return
	var ticks := _cpu_ticks()
	var start := Time.get_ticks_usec()
	var initial_draws := _draws
	var letters := 0
	for step: int in 32:
		var caption: Node = root.get_node("SceneRouter")._production_pause._find_caption(root)
		caption.caption_text.grab_focus()
		await create_timer(0.2).timeout
		var prior: String = bridge._runtime_adapter.current_line_id()
		var before := _draws
		_pending_caption = caption.caption_text
		_first_draw_ratio = -1.0
		var started := Time.get_ticks_usec()
		for pressed: bool in [true, false]:
			var key := InputEventKey.new()
			key.keycode = KEY_ENTER
			key.physical_keycode = KEY_ENTER
			key.pressed = pressed
			root.push_input(key, true)
		var dispatched := Time.get_ticks_usec() - started
		while _draws == before or bridge._runtime_adapter.current_line_id() in ["", prior] \
				or not bridge.is_current_line_presentation_acknowledged() or bridge.is_scene_transition_active():
			await process_frame
		var ack := Time.get_ticks_usec() - started
		var pre_draw := _pre_draw_us - started
		var post_draw := _post_draw_us - started
		var draws := _draws - before
		while not bridge._runtime_adapter.is_current_line_complete() or caption.caption_text.revealing:
			await process_frame
		if not caption.caption_text.is_visible_in_tree() or caption.caption_text.visible_ratio < 1.0:
			push_error("incomplete line")
			quit(1)
			return
		var shown: String = caption.caption_text.get_parsed_text()
		letters += shown.length()
		print("FIRST_DRAW ", _first_draw_ratio)
		print("TIMING dispatch_us ", dispatched, " pre_draw_us ", pre_draw, " post_draw_us ", post_draw,
			" observed_us ", ack, " draws ", draws)
		print("ADVANCE ", bridge._runtime_adapter.current_line_id(), " ", ack)
		print("REVEALED ", shown.sha256_text(), " ", Time.get_ticks_usec() - started)
	print("ACTIVE ", speed, " cpu_ticks ", _cpu_ticks() - ticks, " elapsed_us ", Time.get_ticks_usec() - start,
		" draws ", _draws - initial_draws, " letters ", letters)
	bootstrap.request_quit()

func _cpu_ticks() -> int:
	var file := FileAccess.open("/proc/self/stat", FileAccess.READ)
	var line := file.get_line()
	var fields := line.substr(line.rfind(")") + 2).split(" ")
	return int(fields[11]) + int(fields[12])

func _observe(label: String) -> void:
	await create_timer(1.0).timeout
	var start := Time.get_ticks_usec()
	var frames := Engine.get_process_frames()
	var ticks := _cpu_ticks()
	_draws = 0
	while Time.get_ticks_usec() - start < 2000000: await process_frame
	print("IDLE ", label, " frames ", Engine.get_process_frames() - frames,
		" draws ", _draws, " cpu_ticks ", _cpu_ticks() - ticks)
