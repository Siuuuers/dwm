extends SceneTree

func _initialize() -> void:
	if OS.get_environment("DWM_STARTUP_AUDIT") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	create_timer(120.0).timeout.connect(func(): quit(1))
	_measure.call_deferred()

func _measure() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var bootstrap := root.get_node("ApplicationBootstrap")
	while not bootstrap.runtime_ready: await process_frame
	await create_timer(0.8).timeout
	var button: Button = current_scene.get_node("%SettingButton")
	var started := Time.get_ticks_usec()
	button.pressed.emit()
	var dispatch := Time.get_ticks_usec() - started
	while not is_instance_valid(current_scene._setting_instance): await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
	print("SETTINGS_OPEN ", dispatch, " ", Time.get_ticks_usec() - started)
	var panel: Control = current_scene._setting_instance.settings_content
	var heading: Label = panel.get_node("Heading/CategoryHeading")
	for sample in 9:
		var elapsed := 0
		for percent: int in [100, 150, 125]:
			var tick := Time.get_ticks_usec()
			panel.apply_text_size(percent, false)
			elapsed += Time.get_ticks_usec() - tick
			await process_frame
			if heading.get_theme_font_size("font_size") != int(24 * percent / 100.0):
				push_error("Unexpected Settings text size at %d%%" % percent)
				quit(1)
				return
		print("SETTINGS_SIZE ", sample, " ", elapsed)
	bootstrap.request_quit()
