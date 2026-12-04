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
	for trial in range(4):
		for f in 4:await process_frame
		while not caption._history_admitted():await process_frame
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
		if OS.has_environment("HISTORY_UIA"):
			var position := "bottom" if trial%2 else "top"
			if position == "top": overlay.reading_scroll.scroll_vertical=0
			for frame in 4: await process_frame
			await RenderingServer.frame_post_draw
			var expected := []
			var viewport_rect: Rect2=overlay.reading_scroll.get_global_rect()
			for label in overlay._rows.get_children():
				if label is RichTextLabel and viewport_rect.encloses(label.get_global_rect()):
					expected.append(str(label.name))
			var path := OS.get_environment("HISTORY_UIA").path_join(str(trial)+".json")
			var notice := FileAccess.open(path+".tmp",FileAccess.WRITE)
			notice.store_string(JSON.stringify({"pid":OS.get_process_id(),"close":overlay.close_button.text,"rows":texts,"position":position,"scroll_name":overlay.reading_scroll.accessibility_name,"expected":expected}))
			notice.close()
			if DirAccess.rename_absolute(path+".tmp",path)!=OK:quit(8);return
		else:
			click(overlay.close_button)
		while caption._history_open:await process_frame
		if overlay.visible or bridge._runtime_adapter.current_line_id()!=line:quit(7);return
	await boot.request_quit()
