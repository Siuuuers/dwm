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
	if loc not in ["en","ja"] or OS.get_environment("XDG_DATA_HOME").is_empty(): quit(2); return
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
	var image_scale := Vector2(screen.get_size()) / Vector2(root.content_scale_size)
	var canvas_bounds: Rect2 = gal._canvas.get_global_rect()
	var rect := Rect2i(Rect2(canvas_bounds.position * image_scale, canvas_bounds.size * image_scale)).intersection(Rect2i(Vector2i.ZERO, screen.get_size()))
	if rect.size.x<300 or rect.size.y<300: quit(9);return
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(screen.get_region(rect).get_data())
	var record_image := hash.finish().hex_encode()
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
	var back_ms:=await draw_ms(start)
	if menu._gallery_host.visible or root.gui_get_focus_owner()!=entry:quit(6);return
	start=activate()
	var reopen_ms:=await draw_ms(start)
	if not menu._gallery_host.visible or menu._gallery_instance!=gal or not gal._dialogue.is_visible_in_tree():quit(7);return
	for cycle in range(10):
		if root.gui_get_focus_owner()!=menu._title_home: quit(10);return
		start=activate()
		await draw_ms(start)
		if menu._gallery_host.visible or root.gui_get_focus_owner()!=entry:quit(11);return
		start=activate()
		var dispatch: float=(Time.get_ticks_usec()-start)/1000.0
		var frame: float=await draw_ms(start)
		if not gal._dialogue.is_visible_in_tree() or root.gui_get_focus_owner()!=menu._title_home:quit(12);return
		print("CYCLE ",JSON.stringify([cycle,dispatch,frame]))
		var records: Button = gal._gallery_tabs.get_child(0)
		records.grab_focus()
		start=activate()
		var records_dispatch := (Time.get_ticks_usec()-start)/1000.0
		var records_frame := await draw_ms(start)
		if not gal._canvas.is_visible_in_tree() or gal._ending_tile_grid.get_child_count()!=1: quit(13);return
		var row: Button = gal._ending_tile_grid.get_child(0)
		if root.gui_get_focus_owner()!=row or str(row.get_meta(&"gallery_record_id"))!="passage.umbrella" or row.accessibility_name.is_empty():quit(14);return
		var rec_hash := HashingContext.new()
		rec_hash.start(HashingContext.HASH_SHA256)
		rec_hash.update(root.get_texture().get_image().get_region(rect).get_data())
		print("RECORDS ",JSON.stringify([cycle,records_dispatch,records_frame,rec_hash.finish().hex_encode(),row.accessibility_name,gal._selected_id]))
		dia.grab_focus()
		start=activate()
		await draw_ms(start)
		if not gal._dialogue.is_visible_in_tree() or root.gui_get_focus_owner()!=menu._title_home: quit(15);return
	var profile: Dictionary=root.get_node("ProfileManager").get_profile_snapshot()
	if profile.visited_line_ids.size()!=836 or profile.witnessed_caption_variants.size()!=836 or not load("res://audio/bgm/story_theme.nsf").is_class("VGMStream"):quit(8);return
	print("GALLERY ",JSON.stringify({"locale":loc,"open":opened,"record_sha":record_image,"title_to_open":title_to_open,"artwork":art_ms,"dialogue":dialogue_ms,"back":back_ms,"reopen":reopen_ms,"reopen_focus":str(root.gui_get_focus_owner().get_path())}))
	boot.request_quit()
