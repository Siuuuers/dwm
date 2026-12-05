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

var marks := []
var origin := 0

func stamp(label: String) -> void:
	if origin>0: marks.append([label,Time.get_ticks_usec()-origin,Engine.get_process_frames()])

func watch_scene() -> void:
	stamp("scene.changed")

func run() -> void:
	if OS.get_environment("XDG_DATA_HOME").is_empty() and OS.get_environment("APPDATA").is_empty(): quit(2);return
	var day7 := OS.get_environment("HISTORY_DAY")=="7"
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var boot = root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready: await process_frame
	var ready_us := Time.get_ticks_usec()
	var menu = current_scene
	await RenderingServer.frame_post_draw
	var title_us := Time.get_ticks_usec()
	var load_start := 0
	if day7:
		click(menu.get_node("%LogInButton"))
		while not is_instance_valid(menu._backup_app_instance): await process_frame
		var app = menu._backup_app_instance
		await RenderingServer.frame_post_draw
		click(app.drawer_buttons["slot:1"])
		await RenderingServer.frame_post_draw
		scene_changed.connect(watch_scene)
		process_frame.connect(stamp.bind("frame.begin"))
		RenderingServer.frame_post_draw.connect(stamp.bind("frame.drawn"))
		Engine.set_meta("restore_clock",stamp)
		origin=Time.get_ticks_usec()
		load_start=origin
		stamp("load.click")
		click(app.action_buttons["load"])
		stamp("load.dispatched")
		await RenderingServer.frame_post_draw
		if is_instance_valid(app) and is_instance_valid(app.confirmation):
			stamp("confirm.click")
			click(app.confirmation.confirm_button)
			stamp("confirm.dispatched")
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
	stamp("caption.admitted")
	var line: String=bridge._runtime_adapter.current_line_id()
	if not line.begins_with("line.Day%d." % (7 if day7 else 1)): print("WRONG ",line);quit(4);return
	await RenderingServer.frame_post_draw
	print("RESTORE ", JSON.stringify([line,Time.get_ticks_usec()-load_start,caption.caption_text.accessibility_name]))
	stamp("caption.drawn")
	print("JOURNEY ", JSON.stringify([ready_us,title_us,load_start,Time.get_ticks_usec(),OS.get_static_memory_usage()]))
	origin=0
	print("TIMELINE ",JSON.stringify(marks))
	while caption.caption_text.revealing:await process_frame

	var style = load("res://dialogic/styles/witnessed_caption_style.tres")
	var layout = root.get_node("Dialogic").get_subsystem("Styles").get_layout_node()
	if not is_instance_valid(layout) or layout.get_meta("style")!=style: quit(8);return
	var status: Label=caption._speech_status
	if not is_instance_valid(status) or status.visible or status.accessibility_live!=DisplayServer.LIVE_POLITE: quit(9);return
	if not status.show_failure() or not status.visible or status.text.is_empty() or status.accessibility_name!=status.text: quit(10);return
	print("SPEECH_STATUS ",JSON.stringify([status.text,status.language,status.accessibility_name,status.focus_mode]))
	status.clear_status()
	if status.visible or not status.accessibility_name.is_empty(): quit(11);return
	var layers := []
	for layer in layout.get_layers(): layers.append(layer.scene_file_path)
	print("LAYOUT ",JSON.stringify([layout.scene_file_path,style.get_layer_inherited_info("").path,layers,line,caption.caption_text.get_class()]))
	var host := CanvasLayer.new()
	host.layer=1000
	root.add_child(host)
	var rail = load("res://scripts/ui/witnessed/WitnessedTransportRail.gd").new()
	host.add_child(rail)
	if not rail.bind_localization(root.get_node("LocalizationManager")): quit(12);return
	if not rail.configure_presentation(caption._caption_theme,caption._locale,caption._text_percent,caption._font_style): quit(13);return
	for trial in 16:
		var started := Time.get_ticks_usec()
		for change in 12:
			if not rail.project(true,change%2==0,change%2!=0,true,true,true,true,true,true): quit(14);return
		print("PROJECTION ",Time.get_ticks_usec()-started)
	for mode in ["ordinary","skip","auto","disabled"]:
		var enabled: bool=mode!="disabled"
		if not rail.project(enabled,mode=="skip",mode=="auto",enabled,enabled,enabled,enabled,enabled,enabled): quit(15);return
		if enabled: rail._buttons[&"next"].grab_focus()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var bounds: Rect2=rail.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,rail.size)
		var pixels:=root.get_texture().get_image().get_region(Rect2i(bounds))
		var hash:=HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(pixels.get_data())
		var states := []
		for id in rail.CONTROL_IDS:
			var button: Button=rail._buttons[id]
			if button.disabled==enabled: quit(16);return
			states.append([id,button.disabled,button.has_focus(),button.focus_mode,button.accessibility_name,button.accessibility_description,button.tooltip_text,str(button.get_global_rect()),str(button.get_minimum_size()),button.theme_type_variation])
		print("VISUAL ",JSON.stringify([mode,str(bounds),hash.finish().hex_encode(),states]))
	host.queue_free()
	await process_frame
	print("ROUTE_DONE")
	await boot.request_quit()
