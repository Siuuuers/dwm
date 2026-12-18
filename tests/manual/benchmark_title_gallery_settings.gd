extends SceneTree

var _draws := 0

func _count_draw() -> void:
	_draws += 1

func _initialize() -> void:
	observe.call_deferred()

func _wait_for_draw() -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw

func observe() -> void:
	if OS.get_environment("DWM_STARTUP_AUDIT") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var artwork := OS.get_cmdline_user_args().has("--artwork")
	var title := 0
	var gallery_press := 0
	var gallery_visible := 0
	var settings_press := 0
	var settings_visible := 0
	var ready := 0
	var deadline := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var bootstrap := root.get_node_or_null("ApplicationBootstrap")
		if bootstrap == null or current_scene == null or not bootstrap.title_ready: continue
		if ready == 0 and bootstrap.runtime_ready: ready = Time.get_ticks_usec()
		var gallery: Button = current_scene.get_node_or_null("%GalleryButton")
		if gallery == null: continue
		if title == 0:
			await _wait_for_draw()
			title = Time.get_ticks_usec()
			RenderingServer.frame_post_draw.connect(_count_draw)
		if gallery_press == 0:
			if artwork and ready == 0: continue
			if Time.get_ticks_usec() - title < 150000: continue
			if not gallery.is_visible_in_tree() or gallery.disabled: break
			gallery_press = Time.get_ticks_usec()
			gallery.pressed.emit()
		if gallery_visible == 0:
			var panel: Control = current_scene._gallery_instance
			if not is_instance_valid(panel) or not panel.is_visible_in_tree(): continue
			await _wait_for_draw()
			gallery_visible = Time.get_ticks_usec()
		if artwork:
			if Time.get_ticks_usec() - gallery_visible < 200000: continue
			var panel: Control = current_scene._gallery_instance
			var art := preload("res://scripts/data/ArtManifest.gd")
			var retained := art._gallery_textures.size()
			var start := Time.get_ticks_usec()
			panel._show_gallery_tab("artwork")
			await _wait_for_draw()
			var elapsed := Time.get_ticks_usec() - start
			for row: Button in panel._artwork._rows:
				if row.disabled or row.icon == null or row.icon != art.get_texture(row.name):
					push_error("Artwork benchmark requires all pictures unlocked")
					quit(1)
					return
			print("ARTWORK records=", gallery_visible - gallery_press, " artwork=", elapsed,
				" total=", gallery_visible - gallery_press + elapsed, " retained=", retained)
			bootstrap.request_quit()
			return
		if settings_press == 0:
			if Time.get_ticks_usec() - gallery_visible < 350000: continue
			var settings: Button = current_scene.get_node("%SettingButton")
			if not settings.is_visible_in_tree() or settings.disabled: break
			settings_press = Time.get_ticks_usec()
			settings.pressed.emit()
		if settings_visible == 0:
			var panel: Control = current_scene._setting_instance
			if not is_instance_valid(panel) or not panel.is_visible_in_tree(): continue
			await _wait_for_draw()
			settings_visible = Time.get_ticks_usec()
		if ready == 0: continue
		print("TITLE_SWITCH " + JSON.stringify({
			"draws_after_title": _draws,
			"gallery_us": gallery_visible - gallery_press,
			"settings_us": settings_visible - settings_press,
			"runtime_after_title_us": ready - title,
			"settings_before_runtime": settings_visible < ready,
		}))
		bootstrap.request_quit()
		return
	quit(1)
