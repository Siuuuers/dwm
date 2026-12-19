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
	var scroll := OS.get_cmdline_user_args().has("--scroll")
	var passage := OS.get_cmdline_user_args().has("--passage")
	var records := passage or OS.get_cmdline_user_args().has("--records")
	var refresh := records or OS.get_cmdline_user_args().has("--refresh")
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
			if (artwork or scroll or refresh) and ready == 0: continue
			if Time.get_ticks_usec() - title < 150000: continue
			if not gallery.is_visible_in_tree() or gallery.disabled: break
			gallery_press = Time.get_ticks_usec()
			gallery.pressed.emit()
		if gallery_visible == 0:
			var panel: Control = current_scene._gallery_instance
			if not is_instance_valid(panel) or not panel.is_visible_in_tree(): continue
			await _wait_for_draw()
			gallery_visible = Time.get_ticks_usec()
		if refresh:
			var panel: Control = current_scene._gallery_instance
			if records: panel._focus_entry()
			var samples: Array[int] = []
			for trial in 13:
				var start := Time.get_ticks_usec()
				for index in 200: panel._refresh_tiles()
				if trial > 0: samples.append(Time.get_ticks_usec() - start)
				if records:
					if not _records_in_order(panel, passage):
						push_error("Unexpected Gallery records, replay availability or focus order")
						quit(1)
						return
				elif panel._status_key != "gallery.empty" or not panel._return_button.has_focus():
					push_error("Gallery refresh requires an empty profile and focused Return")
					quit(1)
					return
			print("REFRESH ", JSON.stringify(samples))
			bootstrap.request_quit()
			return
		if scroll:
			if not _benchmark_scroll(current_scene._gallery_instance):
				push_error("Gallery scroll did not preserve the offset or focus order")
				quit(1)
				return
			bootstrap.request_quit()
			return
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

func _benchmark_scroll(panel: Control) -> bool:
	var paper: Control = panel._record_paper
	paper.set_copy("Record", "Long gallery record. ".repeat(100), "en")
	if not paper.has_overflow() or panel._return_button.get_node(panel._return_button.focus_previous) != paper:
		return false
	paper.grab_focus()
	var samples: Array[int] = []
	for trial in 13:
		var start := Time.get_ticks_usec()
		for index in 2000:
			paper.scroll_to(48 if index % 2 == 0 else 96)
		if trial > 0: samples.append(Time.get_ticks_usec() - start)
		if panel._canvas.paper_offset != 96 or not paper.has_focus(): return false
	paper.set_copy("Record", "", "en")
	if paper.has_overflow() or panel._return_button.get_node(panel._return_button.focus_previous) == paper:
		return false
	print("SCROLL ", JSON.stringify(samples))
	return true

func _records_in_order(panel: Control, passage: bool) -> bool:
	if passage and (panel._selected_signature_id() != "passage.umbrella" or not panel._replay_button.visible or panel._replay_button.disabled):
		return false
	var endings: Array = ["passage.umbrella"] if passage else preload("res://scripts/profile/ProfileSchema.gd").ENDING_IDS
	var rows: Array = panel._ending_tile_grid.get_children()
	if rows.size() != endings.size() or not rows[0].has_focus(): return false
	for index in rows.size():
		var row: Button = rows[index]
		if row.get_meta(&"gallery_record_id") != endings[index]: return false
		if index == 0: continue
		var previous: Button = rows[index - 1]
		if row.get_node(row.focus_previous) != previous or previous.get_node(previous.focus_next) != row:
			return false
	return true
