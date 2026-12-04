extends SceneTree

var stage := "startup"
var host: Node
var bridge: Node
var caption: Node
var desk: Control
var started := 0
var drawn := 0
var checks := 0
var broken := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> bool:
	checks += 1
	if not ok:
		broken = true
		printerr("CHECK_FAILED ",stage," ",description)
		quit(2)
	return ok

func frames(count: int) -> void:
	for i in count: await process_frame

func click(button: Control, measure := "") -> void:
	if not check(is_instance_valid(button) and button.is_visible_in_tree(), "clickable control"): return
	var point := button.get_global_transform_with_canvas() * (button.size / 2.0)
	for pressed: bool in [true,false]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.button_mask = 0 if pressed else MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
		if pressed and measure == "": await process_frame
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		if not pressed and measure != "":
			stage = measure
			drawn = 0
			started = Time.get_ticks_usec()
		root.push_input(event,true)
		if not pressed and measure != "": print("DISPATCH ",measure," ",Time.get_ticks_usec()-started)
		await process_frame
	if measure != "":
		var until := Time.get_ticks_msec()+5000
		while drawn == 0 and Time.get_ticks_msec()<until: await process_frame
		if not check(drawn>0,"first qualifying draw"): return
		print("DRAW ",measure," ",drawn)
		started = 0
	await frames(3)

func on_draw() -> void:
	if started==0 or drawn>0: return
	desk = host.get_computer_mount().get_node_or_null("SceneComputerDesktop")
	var opened: bool = host.is_computer_open() and bridge.is_computer_caption_held()
	if stage in ["open","reopen"]:
		if not opened or not is_instance_valid(desk) or not desk.is_visible_in_tree(): return
	elif stage == "close":
		if opened or desk.is_visible_in_tree() or not caption.caption_text.is_visible_in_tree(): return
	elif stage == "minesweeper":
		var app: Control = desk._cached_app_windows.get(&"minesweeper")
		if not opened or desk._active_id!=&"minesweeper" or not is_instance_valid(app) or not app.is_visible_in_tree(): return
	drawn=Time.get_ticks_usec()-started

func key_event(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.physical_keycode = KEY_ENTER
	event.pressed = pressed
	root.push_input(event, true)

func move_mouse(point: Vector2, held: bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(motion,true)

func mouse_event(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	root.push_input(event,true)

func launch(button: Button) -> void:
	var mode := OS.get_environment("DWM_INPUT")
	button.grab_focus()
	await frames(2)
	var point := button.get_global_transform_with_canvas() * (button.size / 2.0)
	var outside := Vector2(3,3)
	if mode in ["cancel","drag","retry"]:
		move_mouse(point,false)
		await frames(1)
		mouse_event(point,true)
		if mode in ["drag","retry"]: await process_frame
		move_mouse(outside,true)
		var cancel_tick := Time.get_ticks_usec()
		mouse_event(outside,false)
		if mode in ["cancel","drag"]:
			await process_frame
			print("CANCEL_FRAME_US ",Time.get_ticks_usec()-cancel_tick)
			await frames(4)
		if not check(desk._active_id == &"" and not desk._cached_app_windows.has(&"minesweeper"),"cancel kept desktop"): return
		print("CANCEL_CACHE ",int(ResourceLoader.has_cached("res://scenes/apps/MinesweeperApp.tscn")))
	if mode == "mouse":
		move_mouse(point,false)
		await process_frame
	stage = "minesweeper"
	drawn = 0
	started = Time.get_ticks_usec()
	if mode == "direct":
		button.pressed.emit()
	elif mode == "mouse":
		mouse_event(point,true)
		await process_frame
		mouse_event(point,false)
	else:
		key_event(true)
		if mode != "immediate": await process_frame
		key_event(false)
	var deadline := Time.get_ticks_msec()+5000
	while drawn==0 and Time.get_ticks_msec()<deadline: await process_frame
	if not check(drawn>0,"board after "+mode): return
	print("INPUT_DRAW_US ",drawn)
	started = 0
	await frames(3)

func run() -> void:
	var proof: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://authored-week-music-day1.json"))
	if not check(FileAccess.get_sha256("user://saves/slot_2.json")==proof.slot_sha256,"baseline slot hash"): return
	if current_scene==null: change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var end := Time.get_ticks_msec()+40000
	while current_scene==null or current_scene.get_node_or_null("%LogInButton")==null:
		if not check(Time.get_ticks_msec()<end,"title deadline"): return
		await process_frame
	var menu := current_scene
	while current_scene.get_node("%LogInButton").disabled or not root.get_node("ApplicationBootstrap").runtime_ready:
		if not check(Time.get_ticks_msec()<end,"enabled title deadline"): return
		await process_frame
	await frames(5)
	if not check(not menu.get_node("%LogInButton").disabled, "enabled setup control"): return
	menu.get_node("%LogInButton").pressed.emit()
	await frames(4)
	while not is_instance_valid(menu._backup_app_instance):
		if not check(Time.get_ticks_msec()<end,"Backup opening deadline"): return
		await process_frame
	var app: Control = menu._backup_app_instance
	if not check(is_instance_valid(app),"Backup opened"): return
	if not check(not app.drawer_buttons["slot:2"].disabled, "enabled setup control"): return
	app.drawer_buttons["slot:2"].pressed.emit()
	await frames(4)
	if not check(not app.action_buttons["load"].disabled, "enabled setup control"): return
	app.action_buttons["load"].pressed.emit()
	await frames(4)
	if is_instance_valid(app) and is_instance_valid(app.confirmation):
		app.confirmation.confirm_button.pressed.emit()
		await frames(4)
	print("SETUP_LOAD ",is_instance_valid(app)," ",current_scene.scene_file_path)
	bridge = root.get_node("DialogicBridge")
	var target: String = proof.saved_native.line_id
	while not bridge.has_active_playback() or bridge._runtime_adapter.current_line_id()!=target or not bridge.is_current_line_presentation_acknowledged():
		if not check(Time.get_ticks_msec()<end,"caption deadline"): return
		await process_frame
	await frames(3)
	host=current_scene
	caption=root.get_node("SceneRouter")._production_pause._find_caption(root)
	var caret: Button = host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer")
	var audio := root.get_node("AudioManager")
	var player: AudioStreamPlayer = audio._playback_port._players[audio._music_player]
	var playback := player.get_stream_playback()
	var music: Dictionary=audio.get_semantic_audio_context()
	var session: Dictionary=bridge.capture_reading_checkpoint(false)
	var profile: Dictionary=root.get_node("ProfileManager").get_profile_snapshot().duplicate(true)
	var pos := player.get_playback_position()
	if not check(player.playing and not paused and caption.caption_text.is_visible_in_tree(),"saved scene visible with music"): return
	print("CAPTION ",target)
	for path in ["res://scenes/desktop/ComputerDesktop.tscn","res://scripts/ui/ComputerDesktop.gd","res://scripts/application/shop/ShopPresentationPort.gd","res://scripts/application/minesweeper/MinesweeperPanelPort.gd"]:
		print("CACHE ",path," ",ResourceLoader.has_cached(path))
	RenderingServer.frame_post_draw.connect(on_draw)
	for action in ["open","close","reopen","minesweeper"]:
		if action=="minesweeper":
			await launch(desk.launcher_buttons[&"minesweeper"])
		else: await click(caret,action)
		if broken: return
		if not check(player.playing and player.get_stream_playback()==playback and audio.get_semantic_audio_context()==music,"music preserved"): return
		if not check(not paused and bridge.capture_reading_checkpoint(false)==session,"reading checkpoint preserved"): return
		if action in ["open","reopen"]:
			var names := []
			for button in desk.launcher_buttons.values():
				if button.is_visible_in_tree(): names.append(button.accessibility_name)
			if not check(names==["Minesweeper","Contacts","Shop","Backup","Settings","Log out"],"launcher names"): return
		if action=="close" and not check(root.gui_get_focus_owner()==caret and bridge._runtime_adapter.current_line_id()==target,"focus and caption restored"): return
	var mine: Control = desk._cached_app_windows[&"minesweeper"]
	var panel: Control = mine.panel
	var worksheet: Control = panel.worksheet
	if not check(worksheet.view_controls.get_parent()==desk.app_footer_slot and worksheet.view_controls.is_visible_in_tree(),"external footer visible"): return
	var rect := Rect2i(panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,panel.size))
	var pixels := root.get_texture().get_image().get_region(rect)
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(pixels.get_data())
	print("PANEL_SHA ",sha.finish().hex_encode())
	var mapping := root.get_final_transform()
	var local_rect := Rect2(Vector2.ZERO,panel.size)
	var mapped_global := mapping * panel.get_global_transform_with_canvas()
	var mapped_rect := Rect2i(mapped_global * local_rect)
	var mapped_clock: Rect2 = mapping * desk.clock_label.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,desk.clock_label.size)
	var texture_bounds := Rect2i(Vector2i.ZERO,root.get_texture().get_size())
	var visible_rect := mapped_rect.intersection(texture_bounds)
	if not check(visible_rect.has_area(),"visible mapped board region"): return
	print("MAPPED_GEOMETRY ",JSON.stringify([str(mapping),str(mapped_rect),str(visible_rect),str(mapped_clock),str(texture_bounds)]))
	var captures: Array[Image] = []
	for minute in [34,35]:
		desk.configure_clock(func(): return {"hour":12,"minute":minute,"second":0})
		await frames(3)
		await RenderingServer.frame_post_draw
		var current: Image = root.get_texture().get_image().get_region(rect)
		captures.append(current)
		var mapped_image := root.get_texture().get_image().get_region(visible_rect)
		var mapped_digest := HashingContext.new()
		mapped_digest.start(HashingContext.HASH_SHA256)
		mapped_digest.update(mapped_image.get_data())
		print("MAPPED_SHA ",minute," ",mapped_digest.finish().hex_encode())
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(current.get_data())
		print("FIXED_SHA ",minute," ",desk.clock_label.text," ",digest.finish().hex_encode())
	var low := Vector2i(rect.size.x,rect.size.y)
	var high := Vector2i(-1,-1)
	var changed := 0
	for y in rect.size.y:
		for x in rect.size.x:
			if captures[0].get_pixel(x,y) == captures[1].get_pixel(x,y): continue
			changed += 1
			low = low.min(Vector2i(x,y))
			high = high.max(Vector2i(x,y))
	print("CLOCK_DELTA ",changed," ",low+rect.position," ",high+rect.position," ",desk.clock_label.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,desk.clock_label.size))
	var focus := root.gui_get_focus_owner()
	print("PANEL_LAYOUT ",JSON.stringify([str(rect),str(worksheet._band),str(panel.dock.position),worksheet.cell_size_menu.accessibility_name,str(focus.get_path()) if is_instance_valid(focus) else "",worksheet.grid.cell_nodes.size()]))
	if not check(player.get_playback_position()>pos,"music clock advanced"): return
	if not check(root.get_node("ProfileManager").get_profile_snapshot()==profile,"profile preserved"): return
	if not check(FileAccess.get_sha256("user://saves/slot_2.json")==proof.slot_sha256,"slot preserved"): return
	var autosave := FileAccess.get_sha256("user://saves/autosave.json") if FileAccess.file_exists("user://saves/autosave.json") else ""
	if not check(autosave==proof.autosave_sha256,"autosave preserved"): return
	RenderingServer.frame_post_draw.disconnect(on_draw)
	print("DESKTOP_PASS")
	root.get_node("ApplicationBootstrap").request_quit()
