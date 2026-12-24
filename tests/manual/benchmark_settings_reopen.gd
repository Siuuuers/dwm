extends "res://tests/integration/authored_week_child.gd"
## English Day1 opening, instant reveal and Auto off; source-process diagnostic only.

## DWM_SETTINGS_TEXT_SIZE selects a registered percentage. DWM_SETTINGS_PREWARM=1
## waits for the normal optional resources before timing the first Settings click.
## DWM_SETTINGS_HOVER_MS adds pointer dwell before the first click, outside the timer.
func test_settings_reopen_latency() -> void:
	_phase = "create"
	if not _setup_authored(false, "Day1"): return
	var size_override := OS.get_environment("DWM_SETTINGS_TEXT_SIZE")
	if not size_override.is_empty():
		assert_true(size_override in ["100", "125", "150"])
		if not _ok(profile.set_preference(&"preferences.accessibility.text_size", int(size_override))): return
	var prewarm := OS.get_environment("DWM_SETTINGS_PREWARM") == "1"
	var hover_ms := int(OS.get_environment("DWM_SETTINGS_HOVER_MS"))
	var hover_bytes := 0
	var hover_ready := false
	var prewarm_us := 0
	var prewarm_bytes := 0
	if prewarm:
		var start := Time.get_ticks_usec()
		var before := OS.get_static_memory_usage()
		var loader := get_node("/root/StartupLoader")
		var paths := BOOTSTRAP.BACKGROUND_RESOURCES
		loader.queue_resources(paths)
		var deadline := Time.get_ticks_msec() + 30000
		while not loader.resources_ready(paths) and not loader.resources_failed(paths) and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		assert_true(loader.resources_ready(paths), "Optional startup resources are ready")
		if not loader.resources_ready(paths): return
		prewarm_us = Time.get_ticks_usec() - start
		prewarm_bytes = OS.get_static_memory_usage() - before
	get_node("/root/SceneRouter").goto_menu()
	if not await _new_from_title(1, _expected[0].line_id): return
	var overlay := get_tree().root.find_child("GutLayer", true, false)
	if overlay is CanvasLayer: overlay.hide()
	var host: Node = get_tree().current_scene
	var caption: Node = _caption()
	var settings_button: Button = caption.transport_rail._settings_button
	var computer: Button = host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer")
	var samples: Array[Dictionary] = []
	var previous_theme_id := 0
	var previous_content_id := 0
	for attempt: int in 5:
		assert_false(host.is_computer_open())
		assert_true(settings_button.is_visible_in_tree())
		assert_false(settings_button.disabled)
		var point := settings_button.get_global_transform_with_canvas() * (settings_button.size / 2.0)
		var events: Array[InputEvent] = []
		for pressed: bool in [true, false]:
			var motion := InputEventMouseMotion.new()
			motion.position = point
			motion.global_position = point
			motion.button_mask = 0 if pressed else MOUSE_BUTTON_MASK_LEFT
			events.append(motion)
			var button := InputEventMouseButton.new()
			button.position = point
			button.global_position = point
			button.button_index = MOUSE_BUTTON_LEFT
			button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			button.pressed = pressed
			events.append(button)
		await get_tree().process_frame
		if attempt == 0 and hover_ms > 0:
			var paths: Array[String] = load("res://scripts/ui/UiTypography.gd").pending_font_paths(
				profile.get_preference(&"preferences.accessibility.text_size", 125),
				profile.get_preference(&"preferences.accessibility.font_style", "pixel"))
			var before := OS.get_static_memory_usage()
			get_viewport().push_input(events[0], true)
			await get_tree().create_timer(hover_ms / 1000.0).timeout
			hover_bytes = OS.get_static_memory_usage() - before
			hover_ready = get_node("/root/StartupLoader").resources_ready(paths)
			assert_false(host.is_computer_open())
		var started := Time.get_ticks_usec()
		for event: InputEvent in events: get_viewport().push_input(event, true)
		var dispatch_us := Time.get_ticks_usec() - started
		await get_tree().process_frame
		var following_frame_us := Time.get_ticks_usec() - started
		var post_draw_us: Variant = null
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			post_draw_us = Time.get_ticks_usec() - started
		assert_true(host.is_computer_open())
		var content: SettingsContent = host.get_computer_mount().find_child("SettingsContent", true, false)
		assert_not_null(content)
		if content == null: return
		assert_true(content.is_visible_in_tree())
		assert_true(content.interaction_enabled)
		assert_not_null(content.theme)
		if content.theme == null: return
		var locale_control: OptionButton = content.controls[&"preferences.language.primary_locale_id"]
		assert_true(locale_control.is_visible_in_tree())
		assert_false(locale_control.disabled)
		assert_false(computer.disabled)
		assert_eq(bridge._reading_session.ledger.snapshot().captions.back().beat.line_id, _expected[0].line_id)
		var theme_id := content.theme.get_instance_id()
		var content_id := content.get_instance_id()
		if attempt > 0: assert_eq(content_id, previous_content_id, "Settings instance is reused")
		samples.append({"attempt": attempt + 1, "first_open": attempt == 0,
			"input_dispatch_us": dispatch_us, "input_to_following_process_frame_us": following_frame_us,
			"input_to_post_draw_us": post_draw_us, "theme_id": theme_id,
			"theme_reused": attempt > 0 and theme_id == previous_theme_id,
			"content_id": content_id, "locale_control_enabled": not locale_control.disabled})
		previous_theme_id = theme_id
		previous_content_id = content_id
		await _click(computer)
		assert_false(host.is_computer_open())
		assert_false(settings_button.disabled)
		assert_eq(bridge._runtime_adapter.current_line_id(), _expected[0].line_id)
	var report := {"revision": OS.get_environment("DWM_BENCHMARK_REVISION"),
		"engine": Engine.get_version_info().string, "display": DisplayServer.get_name(),
		"hover_ms": hover_ms, "hover_bytes": hover_bytes, "hover_ready": hover_ready,
		"prewarm_us": prewarm_us, "prewarm_bytes": prewarm_bytes,
		"prewarmed": prewarm, "locale": "en", "reveal": "instant", "auto": false,
		"text_size": profile.get_preference(&"preferences.accessibility.text_size", 0),
		"window_size": [get_window().size.x, get_window().size.y], "samples": samples,
		"limits": "Source project; Day1 opening after authored setup; first open is not cold OS cache. Process-frame and post-draw endpoints are not physical display latency. Assertions and event construction are outside timers."}
	print("SETTINGS_REOPEN_LATENCY " + JSON.stringify(report))
	_write_json("user://settings-reopen-latency.json", report)
