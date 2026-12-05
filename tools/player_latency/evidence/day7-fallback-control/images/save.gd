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

func shape_sources(font: Font, text: String, size: int, locale: String, target: RID) -> Array:
	var ts := TextServerManager.get_primary_interface()
	var buffer := ts.create_shaped_text()
	if not ts.shaped_text_add_string(buffer,text,font.get_rids(),size,{},locale):
		ts.free_rid(buffer)
		return []
	var target_count := 0
	var other_count := 0
	var missing := 0
	for g in ts.shaped_text_get_glyphs(buffer):
		if g.index == 0: missing+=1
		if g.font_rid==target: target_count+=1
		else: other_count+=1
	ts.free_rid(buffer)
	return [target_count,other_count,missing]

func catalog_coverage(lang: String, target: RID) -> bool:
	var typography = load("res://scripts/ui/UiTypography.gd")
	var font: Font = typography.story_font(lang,125,"pixel")
	var chain := font.get_rids()
	var ts := TextServerManager.get_primary_interface()
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://localization/story/"+lang+".json"))
	var count := 0
	var used := {}
	var outside := 0
	var missing := 0
	for key in data:
		if not str(key).begins_with("line."): continue
		count+=1
		var buf := ts.create_shaped_text()
		if not ts.shaped_text_add_string(buf,data[key],chain,30,{},lang): return false
		for glyph in ts.shaped_text_get_glyphs(buf):
			if glyph.font_rid==target:
				used[key]=int(used.get(key,0))+1
			elif not chain.has(glyph.font_rid): outside+=1
			if glyph.index==0: missing+=1
		ts.free_rid(buf)
	print("CATALOG ",JSON.stringify([lang,count,chain.size(),used,outside,missing]))
	return count>0

func stress_image(font: Font, lang: String) -> void:
	var viewport := SubViewport.new()
	viewport.size=Vector2i(96,96)
	viewport.transparent_bg=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var row := Label.new()
	row.language=lang
	row.text=String.chr(0x3401)
	row.add_theme_font_override("font",font)
	row.add_theme_font_size_override("font_size",30)
	viewport.add_child(row)
	await process_frame
	await RenderingServer.frame_post_draw
	var img := viewport.get_texture().get_image()
	var rect := img.get_used_rect()
	if img.save_png(OS.get_environment("DWM_GLYPH_IMAGE")+"-"+lang+".png")!=OK: quit(47);return
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(img.get_data())
	print("RARE_IMAGE ",JSON.stringify([lang,str(rect),hash.finish().hex_encode()]))
	viewport.queue_free()

func watch_scene() -> void:
	stamp("scene.changed")

var loader: Node
var samples := []
func record_loader() -> void:
	samples.append([Time.get_ticks_usec(),str(loader._phase),str(loader._active),loader._runtime_install_index])

var runtime_ready_us := 0
func mark_runtime_ready() -> void:
	runtime_ready_us = Time.get_ticks_usec()

func run() -> void:
	if OS.get_environment("XDG_DATA_HOME").is_empty() and OS.get_environment("APPDATA").is_empty(): quit(2);return
	var day7 := OS.get_environment("HISTORY_DAY")=="7"
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var boot = root.get_node("ApplicationBootstrap")
	if boot.runtime_ready: mark_runtime_ready()
	else: boot.application_ready.connect(mark_runtime_ready, CONNECT_ONE_SHOT)
	while not is_instance_valid(current_scene) or not current_scene.has_node("%LogInButton") or current_scene.get_node("%LogInButton").disabled: await process_frame
	var ready_us := Time.get_ticks_usec()
	var menu = current_scene
	await RenderingServer.frame_post_draw
	var title_us := Time.get_ticks_usec()
	var load_start := 0
	if day7:
		var early := not bool(boot.runtime_ready)
		loader=root.get_node("StartupLoader")
		record_loader()
		process_frame.connect(record_loader)
		var login_us := Time.get_ticks_usec()
		click(menu.get_node("%LogInButton"))
		while not is_instance_valid(menu._backup_app_instance): await process_frame
		var app = menu._backup_app_instance
		await RenderingServer.frame_post_draw
		var drawer_us := Time.get_ticks_usec()
		process_frame.disconnect(record_loader)
		print("LOADER_SAMPLES ",JSON.stringify(samples))
		print("LOGIN ",JSON.stringify([early,login_us,runtime_ready_us,drawer_us,app.drawer_buttons["slot:1"].disabled]))
		click(app.drawer_buttons["slot:1"])
		await RenderingServer.frame_post_draw
		scene_changed.connect(watch_scene)
		process_frame.connect(stamp.bind("frame.begin"))
		RenderingServer.frame_pre_draw.connect(stamp.bind("frame.pre_draw"))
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

	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	for leaf: RichTextLabel in [caption.caption_text,caption.secondary_caption]:
		if leaf.is_visible_in_tree():
			var rect := Rect2i(leaf.get_global_rect()).intersection(Rect2i(Vector2i.ZERO,shot.get_size()))
			if rect.size.x <= 0 or rect.size.y <= 0: quit(23);return
			var pixels := shot.get_region(rect).get_data()
			var digest := HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			digest.update(pixels)
			print("LEAF ",JSON.stringify([leaf.name,str(rect),digest.finish().hex_encode()]))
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
	var dual := OS.get_environment("HISTORY_LANGUAGE")=="dual"
	var primary: String=caption.caption_text.get_parsed_text()
	var secondary: String=caption.secondary_caption.get_parsed_text()
	if primary.is_empty() or dual!=caption.secondary_caption.is_visible_in_tree(): quit(17);return
	if dual and secondary.is_empty(): quit(18);return
	print("CAPTION ",JSON.stringify([caption._locale,primary.sha256_text(),dual,secondary.sha256_text() if dual else ""]))
	var rail = caption.transport_rail
	var button: Button=rail._buttons[&"auto"]
	while button.disabled: await process_frame
	if rail._auto_enabled: quit(12);return
	await RenderingServer.frame_post_draw
	for i in 8:
		var enabled := i%2==0
		var started := Time.get_ticks_usec()
		click(button)
		var dispatched := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var drawn := Time.get_ticks_usec()
		var current: String=bridge._runtime_adapter.current_line_id()
		print("AUTO_CLICK ",JSON.stringify([i,enabled,rail._auto_enabled,current,button.accessibility_name,dispatched-started,drawn-started]))
		if rail._auto_enabled!=enabled or current!=line: quit(13);return
	var face: Font = caption.caption_text.get_theme_font("normal_font")
	var size: int = caption.caption_text.get_theme_font_size("normal_font_size")
	var path := "res://assets/ui/contacts/fonts/source-han-sans-hc-regular.otf"
	var cached := ResourceLoader.has_cached(path)
	var hk: FontFile = load(path)
	var rid: RID = hk.get_rids()[0]
	var selected := shape_sources(face,caption.caption_text.get_parsed_text(),size,"ja",rid)
	var challenge := shape_sources(face,String.chr(0x3401),size,"ja",rid)
	print("COVERAGE ",JSON.stringify([cached,face.get_rids().find(rid),selected,challenge]))
	for lang in ["ja","ko"]:
		if not catalog_coverage(lang,rid): quit(35);return
		var typography = load("res://scripts/ui/UiTypography.gd")
		await stress_image(typography.story_font(lang,125,"pixel"),lang)
	print("ROUTE_DONE")
	await boot.request_quit()
