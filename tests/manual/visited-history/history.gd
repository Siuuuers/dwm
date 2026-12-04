extends SceneTree

func _initialize() -> void:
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
	if day7:
		click(menu.get_node("%LogInButton"))
		while not is_instance_valid(menu._backup_app_instance): await process_frame
		var app = menu._backup_app_instance
		await RenderingServer.frame_post_draw
		click(app.drawer_buttons["slot:1"])
		await RenderingServer.frame_post_draw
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
	for trial in range(1):
		await RenderingServer.frame_post_draw
		var start:=Time.get_ticks_usec()
		click(caption.transport_rail._history_button)
		var dispatch:=Time.get_ticks_usec()-start
		while not caption._history_open:await process_frame
		await RenderingServer.frame_post_draw
		var first:=Time.get_ticks_usec()-start
		var overlay=caption._history_overlay
		var bar: ScrollBar=overlay.reading_scroll.get_v_scroll_bar()
		var texts:= []
		for child in overlay._rows.get_children():
			if child is RichTextLabel:texts.append([child.name,child.language,child.get_parsed_text()])
		var proof:=JSON.stringify(texts).sha256_text()
		if texts.is_empty() or root.gui_get_focus_owner()!=overlay.reading_scroll or overlay.reading_scroll.scroll_vertical!=0:quit(5);return
		var top:=root.get_texture().get_image().get_region(Rect2i(60,120,850,430)).get_data()
		overlay.reading_scroll.scroll_vertical=ceil(bar.max_value)
		await RenderingServer.frame_post_draw
		var bottom:=root.get_texture().get_image().get_region(Rect2i(60,120,850,430)).get_data()
		var hasher:=HashingContext.new()
		hasher.start(HashingContext.HASH_SHA256)
		hasher.update(top)
		hasher.update(bottom)
		print("HISTORY ",JSON.stringify({"trial":trial,"day":7 if day7 else 1,"line":line,"rows":texts.size(),"dispatch_ms":dispatch/1000.0,"open_ms":first/1000.0,"text_hash":proof,"pixels":hasher.finish().hex_encode(),"scroll":overlay.reading_scroll.scroll_vertical}))
		click(overlay.close_button)
		while caption._history_open:await process_frame
		if overlay.visible or bridge._runtime_adapter.current_line_id()!=line:quit(7);return
	var session = bridge._reading_session
	var digest := ""
	var times := []
	var tail_matches := false
	for attempt in 21:
		var start := Time.get_ticks_usec()
		var projection: Dictionary = session.project_scene_day_history({})
		times.append(Time.get_ticks_usec()-start)
		if not projection.ok:print("FAILED ",projection);quit(8);return
		var rows: Array = projection.value.captions
		for row: Dictionary in rows:
			if row.publication_id == session.ledger._sequence.back().publication_id:
				tail_matches = row.line_id == line
				row.publication_id = "current"
		var hash_rows := JSON.stringify(rows).sha256_text()
		if attempt and hash_rows != digest:quit(9);return
		digest = hash_rows
	if not tail_matches:quit(10);return
	print("PROJECT ",JSON.stringify({"us":times,"rows":digest,"sections":session.player_progress.history_sections.size()}))
	await boot.request_quit()
