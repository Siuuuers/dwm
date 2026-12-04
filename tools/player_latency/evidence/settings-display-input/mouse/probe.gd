extends "res://tests/scene/test_settings_window_mode_live.gd"

const NATIVE_PORT := preload("res://scripts/display/WindowModePort.gd")

func _mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	get_tree().root.push_input(event, true)

func _move(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	get_tree().root.push_input(motion, true)

func test_confirm_display_option() -> void:
	var native := OS.get_name() == "Windows"
	_physical = NATIVE_PORT.new() if native else PhysicalWindow.new()
	var initial: Dictionary = _physical.capture_output()
	if not initial.ok:
		fail_test("No window output")
		return
	_window = WINDOW.new(_physical)
	add_child(_window)
	var initialized: Dictionary = _window.initialize(_profile, _audio.get_settings_output_transactions())
	assert_true(initialized.ok, str(initialized))
	if not initialized.ok: return
	var host := SubViewportContainer.new()
	host.size = Vector2(800, 656)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	layer.add_child(host)
	_surface = SubViewport.new()
	_surface.size = Vector2i(800, 656)
	_surface.gui_embed_subwindows = true
	host.add_child(_surface)
	_surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_app = SETTINGS.instantiate()
	_app.get_node("SettingsContent").configure_services({"profile": _profile, "localization": _localization,
		"input": _input, "audio": _audio, "volume": _audio, "window": _window, "tts": null,
		"profile_reset_admission": func() -> bool: return true})
	_app.get_node("LocalePresentationRoot").set("_localization", _localization)
	_surface.add_child(_app)
	_app.show_window()
	_content = _app.settings_content
	_content.select_category("display")
	await _settle()
	var opts: Array = _window.get_available_window_sizes()
	print("DISPLAY_WORKLOAD ", OS.get_name(), " ", opts)
	for cycle in 2:
		for target: String in ["1600x900", "1280x720", "borderless", "windowed"]:
			var resize := target.contains("x")
			if resize and (target not in opts or target == _window.get_applied_size()): continue
			var path := &"preferences.display.window_size" if resize else WINDOW_PATH
			var option: OptionButton = _content.control_for(path)
			option.grab_focus()
			await RenderingServer.frame_post_draw
			assert_same(_surface.gui_get_focus_owner(), option)
			var center := option.get_global_transform_with_canvas() * (option.size / 2)
			_move(center)
			_mouse(center, true)
			_mouse(center, false)
			await RenderingServer.frame_post_draw
			var popup := option.get_popup()
			assert_true(popup.visible and popup.is_embedded(), "option menu opened via click")
			if not popup.visible: return
			var index := -1
			for i in option.item_count:
				if option.get_item_metadata(i) == target: index = i
			assert_gte(index, 0)
			var point := Vector2(popup.position) + Vector2(popup.size.x / 2.0, popup.size.y * (index + 0.5) / option.item_count)
			_move(point)
			await RenderingServer.frame_post_draw
			var prior_revision: int = _profile.get_profile_revision()
			var previous_size := get_tree().root.size
			var start := Time.get_ticks_usec()
			_mouse(point, true)
			_mouse(point, false)
			var dispatch := Time.get_ticks_usec() - start
			var captured: Dictionary = _physical.capture_output()
			assert_true(captured.ok)
			var frames := 0
			var drawn := 0
			var arrived := false
			while frames < 60:
				await RenderingServer.frame_post_draw
				drawn = Time.get_ticks_usec() - start
				frames += 1
				arrived = not native or (get_tree().root.size != previous_size if target == "borderless" else get_tree().root.size == captured.value.size)
				if arrived and not popup.visible: break
			assert_true(arrived)
			assert_false(popup.visible)
			assert_eq(_selected(option), target)
			assert_eq(_profile.get_profile_revision(), prior_revision + 1)
			assert_eq(_profile.get_preference(path), target)
			var focused := _surface.gui_get_focus_owner()
			assert_true(focused == null or focused == option)
			print("DISPLAY_FOCUS ", target, " ", "none" if focused == null else "option")
			assert_true(_physical.output_matches(_window.get_applied_mode(), _window.get_applied_size()))
			if native and target == "borderless":
				var output: Array = []
				var status := OS.execute("pwsh", PackedStringArray(["-NoProfile","-NonInteractive","-File",
					ProjectSettings.globalize_path("res://tools/testing/Get-NativeWindowBounds.ps1"),"-GodotProcessId",str(OS.get_process_id())]), output, true)
				var bounds: Variant = JSON.parse_string("".join(output)) if status == 0 else null
				assert_true(bounds is Dictionary and bounds.get("client") is Dictionary and bounds.get("work_area") is Dictionary and bounds.client == bounds.work_area)
				if bounds is Dictionary: print("DISPLAY_BOUNDS ", JSON.stringify(bounds))
			print("DISPLAY_INPUT ", JSON.stringify({"cycle":cycle,"target":target,"dispatch_us":dispatch,"draw_us":drawn,"frames":frames,"drawn_size":str(get_tree().root.size),"output_size":str(captured.value.size)}))
	var reader := PROFILE.new()
	add_child(reader)
	assert_true(reader.initialize(STORAGE.new("settings-window-live.memory", _files)).ok)
	assert_eq(reader.get_preference(WINDOW_PATH), _profile.get_preference(WINDOW_PATH))
	assert_eq(reader.get_preference(&"preferences.display.window_size"), _profile.get_preference(&"preferences.display.window_size"))
	reader.free()
	assert_true(_physical.restore_output(initial.value).ok)
	_surface.free()
	_surface = null
	layer.free()
