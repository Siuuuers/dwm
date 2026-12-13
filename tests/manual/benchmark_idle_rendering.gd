extends SceneTree

var _draws := 0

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
	create_timer(90.0).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var bootstrap := root.get_node("ApplicationBootstrap")
	while not bootstrap.get_startup_state().get("ready", false): await process_frame
	var profile := root.get_node("ProfileManager")
	if not profile.set_preference(&"preferences.reading.reveal_speed", "instant").ok:
		quit(1)
		return
	RenderingServer.frame_post_draw.connect(func(): _draws += 1)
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
	await _observe("caption")
	if not profile.has_displayed_artwork("picture1") or not profile.has_displayed_artwork("picture2"):
		push_error("Missing first scene artwork discoveries")
		quit(1)
		return
	for step: int in 32:
		var caption: Node = root.get_node("SceneRouter")._production_pause._find_caption(root)
		caption.caption_text.grab_focus()
		await create_timer(0.2).timeout
		var prior: String = bridge._runtime_adapter.current_line_id()
		var before := _draws
		var started := Time.get_ticks_usec()
		for pressed: bool in [true, false]:
			var key := InputEventKey.new()
			key.keycode = KEY_ENTER
			key.physical_keycode = KEY_ENTER
			key.pressed = pressed
			root.push_input(key, true)
		while _draws == before or bridge._runtime_adapter.current_line_id() in ["", prior] \
				or not bridge.is_current_line_presentation_acknowledged() or bridge.is_scene_transition_active():
			await process_frame
		print("ADVANCE ", bridge._runtime_adapter.current_line_id(), " ", Time.get_ticks_usec() - started)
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
