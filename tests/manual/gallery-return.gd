extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func activate() -> int:
	var t := Time.get_ticks_usec()
	for down: bool in [true,false]:
		var k := InputEventKey.new()
		k.keycode = KEY_ENTER
		k.physical_keycode = KEY_ENTER
		k.pressed = down
		root.push_input(k,true)
	return t

func draw_ms(start: int) -> float:
	await RenderingServer.frame_post_draw
	return (Time.get_ticks_usec()-start)/1000.0

func run() -> void:
	var loc := OS.get_environment("TEST_LOCALE")
	if loc not in ["en","ja"] or (OS.get_environment("XDG_DATA_HOME").is_empty() and OS.get_environment("APPDATA").is_empty()): quit(2); return
	var boot = root.get_node("ApplicationBootstrap")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var menu: Node
	var entry: Button
	while not is_instance_valid(entry):
		await process_frame
		menu=current_scene
		if boot.title_ready and is_instance_valid(menu) and menu.is_node_ready():
			entry=menu.get_node_or_null("%GalleryButton")
			if entry!=null and (entry.disabled or not entry.is_visible_in_tree()):entry=null
	await RenderingServer.frame_post_draw
	var title_time := Time.get_ticks_usec()
	while not boot.runtime_ready or not root.get_node("StartupLoader").resources_ready(menu.TITLE_DESTINATIONS.gallery): await process_frame
	entry.grab_focus()
	var start := activate()
	while not is_instance_valid(menu._gallery_instance) or not menu._gallery_host.visible: await process_frame
	var opened := await draw_ms(start)
	var title_to_open := (Time.get_ticks_usec()-title_time)/1000.0
	var gal: Control=menu._gallery_instance
	var art: Button=gal._gallery_tabs.get_child(1)
	var dia: Button=gal._gallery_tabs.get_child(2)
	var screen := root.get_texture().get_image()
	var rect := Rect2i(gal._canvas.get_global_rect()).intersection(Rect2i(Vector2i.ZERO,screen.get_size()))
	if rect.size.x<300 or rect.size.y<300: quit(9);return
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(screen.get_region(rect).get_data())
	var record_image := hash.finish().hex_encode()
	var out := OS.get_environment("GALLERY_PIXEL_DIR")
	var image_scale := Vector2(screen.get_size()) / Vector2(root.content_scale_size)
	var canvas_bounds: Rect2 = gal._canvas.get_global_rect()
	var crop := Rect2i(Rect2(canvas_bounds.position * image_scale, canvas_bounds.size * image_scale)).intersection(Rect2i(Vector2i.ZERO,screen.get_size()))
	var clock_bounds: Rect2 = menu._clock_label.get_global_rect()
	var clock_rect := Rect2i(Rect2(clock_bounds.position * image_scale, clock_bounds.size * image_scale))
	var metadata := {"original_crop":str(rect),"corrected_crop":str(crop),"clock_rect":str(clock_rect),"image_size":str(screen.get_size()),"clock":menu._clock_label.text,"native_hash":record_image}
	var meta := FileAccess.open(out+"/metadata.json", FileAccess.WRITE)
	meta.store_string(JSON.stringify(metadata))
	meta.close()
	if screen.save_png(out+"/native.png") != OK: quit(13);return
	for minute: int in [46,47,48,49,50,51]:
		menu._clock_label.set_foreground_eligible(true)
		menu._clock_label.configure_clock(func() -> Dictionary: return {"hour":6,"minute":minute,"second":0})
		await process_frame
		await RenderingServer.frame_post_draw
		var fixed := root.get_texture().get_image()
		if menu._clock_label.text != "06:%02d" % minute or fixed.save_png(out+"/fixed-%d.png" % minute) != OK: quit(14);return
	var labels: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("GALLERY_LABELS")))[loc]
	if art.accessibility_name!=labels.art or dia.accessibility_name!=labels.dialogue: quit(3);return
	art.grab_focus()
	start=activate()
	var art_ms:=await draw_ms(start)
	if not gal._artwork.is_visible_in_tree() or gal._artwork._caption.text!=labels.artEmpty: quit(4);return
	dia.grab_focus()
	start=activate()
	var dialogue_ms:=await draw_ms(start)
	if not gal._dialogue.is_visible_in_tree() or gal._dialogue._empty.accessibility_name!=labels.dialogueEmpty or root.gui_get_focus_owner()!=menu._title_home:quit(5);return
	start=activate()
	var first_dispatch := (Time.get_ticks_usec()-start)/1000.0
	var back_ms:=await draw_ms(start)
	if menu._gallery_host.visible or root.gui_get_focus_owner()!=entry:quit(6);return
	start=activate()
	var reopen_ms:=await draw_ms(start)
	if not menu._gallery_host.visible or menu._gallery_instance!=gal or not gal._dialogue.is_visible_in_tree():quit(7);return
	var returns := []
	for cycle in range(10):
		if root.gui_get_focus_owner()!=menu._title_home: quit(10);return
		start=activate()
		var back_dispatch := (Time.get_ticks_usec()-start)/1000.0
		var back_frame := await draw_ms(start)
		returns.append([back_dispatch,back_frame])
		if menu._gallery_host.visible or root.gui_get_focus_owner()!=entry:quit(11);return
		start=activate()
		var dispatch: float=(Time.get_ticks_usec()-start)/1000.0
		var frame: float=await draw_ms(start)
		if not gal._dialogue.is_visible_in_tree() or root.gui_get_focus_owner()!=menu._title_home:quit(12);return
		print("CYCLE ",JSON.stringify([cycle,dispatch,frame]))
	var profile: Dictionary=root.get_node("ProfileManager").get_profile_snapshot()
	if profile.visited_line_ids.size()!=836 or profile.witnessed_caption_variants.size()!=836 or not load("res://audio/bgm/story_theme.nsf").is_class("VGMStream"):quit(8);return
	print("GALLERY ",JSON.stringify({"locale":loc,"open":opened,"record_sha":record_image,"title_to_open":title_to_open,"artwork":art_ms,"dialogue":dialogue_ms,"returns":returns,"first_dispatch":first_dispatch,"back":back_ms,"reopen":reopen_ms,"reopen_focus":str(root.gui_get_focus_owner().get_path())}))
	boot.request_quit()
