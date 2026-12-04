extends Node

var samples: Array = []
var cancelled_us := 0

var stage := "startup"
var host: Node
var bridge: Node
var caption: Node
var desk: Control
var started := 0
var drawn := 0
var checks := 0
var broken := false

func _ready() -> void:
	if OS.has_environment("DWM_RELEASE_GESTURES"):
		run.call_deferred()

func check(ok: bool, description: String) -> bool:
	checks += 1
	if not ok:
		broken = true
		printerr("CHECK_FAILED ",stage," ",description)
		get_tree().quit(2)
	return ok

func frames(count: int) -> void:
	for i in count: await get_tree().process_frame

func click(button: Control, measure := "") -> void:
	if not check(is_instance_valid(button) and button.is_visible_in_tree(), "clickable control"): return
	var point := button.get_global_transform_with_canvas() * (button.size / 2.0)
	for pressed: bool in [true,false]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.button_mask = 0 if pressed else MOUSE_BUTTON_MASK_LEFT
		get_tree().root.push_input(motion,true)
		if pressed and measure == "": await get_tree().process_frame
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
		get_tree().root.push_input(event,true)
		if not pressed and measure != "": print("DISPATCH ",measure," ",Time.get_ticks_usec()-started)
		await get_tree().process_frame
	if measure != "":
		var until := Time.get_ticks_msec()+5000
		while drawn == 0 and Time.get_ticks_msec()<until: await get_tree().process_frame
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
	get_tree().root.push_input(event, true)

func move_mouse(point: Vector2, held: bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	get_tree().root.push_input(motion,true)

func mouse_event(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	get_tree().root.push_input(event,true)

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
		if mode in ["drag","retry"]: await get_tree().process_frame
		move_mouse(outside,true)
		var cancel_tick := Time.get_ticks_usec()
		mouse_event(outside,false)
		if mode in ["cancel","drag"]:
			await get_tree().process_frame
			print("CANCEL_FRAME_US ",Time.get_ticks_usec()-cancel_tick)
			await frames(4)
		if not check(desk._active_id == &"" and not desk._cached_app_windows.has(&"minesweeper"),"cancel kept desktop"): return
		print("CANCEL_CACHE ",int(ResourceLoader.has_cached("res://scenes/apps/MinesweeperApp.tscn")))
	if mode == "mouse":
		move_mouse(point,false)
		await get_tree().process_frame
	stage = "minesweeper"
	drawn = 0
	started = Time.get_ticks_usec()
	if mode == "direct":
		button.pressed.emit()
	elif mode == "mouse":
		mouse_event(point,true)
		await get_tree().process_frame
		mouse_event(point,false)
	else:
		key_event(true)
		if mode != "immediate": await get_tree().process_frame
		key_event(false)
	var deadline := Time.get_ticks_msec()+5000
	while drawn==0 and Time.get_ticks_msec()<deadline: await get_tree().process_frame
	if not check(drawn>0,"board after "+mode): return
	print("INPUT_DRAW_US ",drawn)
	started = 0
	await frames(3)

func measure_gestures(grid: Control) -> void:
	var cell: Control = grid.cell_nodes[0]
	var point: Vector2 = cell.get_global_transform_with_canvas() * (cell.size / 2)
	var index := 0
	if not check("flag" in grid.projection.cells[index].actions,"flag available"): return
	var commands: Array = []
	grid.cell_action_requested.connect(func(action,idx,revision): commands.append([str(action),idx,revision,Time.get_ticks_usec()]))
	for i in range(12):
		await RenderingServer.frame_post_draw
		var before := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		print("IDLE_FRAME_US ",Time.get_ticks_usec()-before)
	var start_revision: int = grid.projection.revision
	var canceled_touch := InputEventScreenTouch.new()
	canceled_touch.index = 0
	canceled_touch.position = point
	canceled_touch.pressed = true
	var canceled_at := Time.get_ticks_usec()
	get_tree().root.push_input(canceled_touch,true)
	await get_tree().process_frame
	canceled_touch.pressed = false
	canceled_touch.canceled = true
	get_tree().root.push_input(canceled_touch,true)
	var cancel_elapsed := Time.get_ticks_usec()-canceled_at
	await frames(2)
	if not check(cancel_elapsed<500000 and commands.is_empty() and grid.projection.revision==start_revision and grid.projection.cells[index].mark=="none","short cancelled hold left board intact"): return
	cancelled_us = cancel_elapsed
	for gesture in ["touch","mouse","mouse","touch","touch","mouse","mouse","touch"]:
		await get_tree().process_frame
		var old_count := commands.size()
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = point
		touch.pressed = true
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_RIGHT
		mouse.button_mask = MOUSE_BUTTON_MASK_RIGHT
		mouse.pressed = true
		var start := Time.get_ticks_usec()
		if gesture == "touch":
			get_tree().root.push_input(touch,true)
			if not check(grid.has_held_touch(),"touch admitted"): return
		else:
			get_tree().root.push_input(mouse,true)
			mouse.pressed = false
			mouse.button_mask = 0
			get_tree().root.push_input(mouse,true)
		var expected := "flag" if old_count%2==0 else "none"
		while true:
			await RenderingServer.frame_post_draw
			if grid.projection.cells[index].mark == expected: break
			if not check(Time.get_ticks_usec()-start<2000000,"gesture published "+gesture+" "+str(commands)): return
		var end := Time.get_ticks_usec()
		if gesture == "touch":
			touch.pressed = false
			get_tree().root.push_input(touch,true)
		if not check(commands.size()==old_count+1,"single gesture command"): return
		var action: Array = commands[-1]
		if not check(action[0]==("flag" if expected=="flag" else "unflag") and action[1]==index,"correct action"): return
		if not check(gesture!="touch" or action[3]-start>=500000,"hold threshold preserved"): return
		if not check(action[2]==start_revision+old_count and grid.projection.revision==action[2]+1,"exactly one revision advanced"): return
		samples.append([gesture,action[0],action[3]-start,end-start,action[2],grid.projection.revision,JSON.stringify(grid.projection).sha256_text()])
		print("GESTURE ",gesture," ",action[0]," ",action[3]-start," ",end-start," ",action[2]," ",grid.projection.revision," ",JSON.stringify(grid.projection).sha256_text())
		await frames(2)

func run() -> void:
	var proof: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://authored-week-music-day1.json"))
	if not check(FileAccess.get_sha256("user://saves/slot_2.json")==proof.slot_sha256,"baseline slot hash"): return
	if not check(OS.has_feature("template") and not OS.has_feature("editor"), "release template"): return
	var end := Time.get_ticks_msec()+40000
	while get_tree().current_scene==null or get_tree().current_scene.get_node_or_null("%LogInButton")==null:
		if not check(Time.get_ticks_msec()<end,"title deadline"): return
		await get_tree().process_frame
	var menu := get_tree().current_scene
	while get_tree().current_scene.get_node("%LogInButton").disabled or not get_tree().root.get_node("ApplicationBootstrap").runtime_ready:
		if not check(Time.get_ticks_msec()<end,"enabled title deadline"): return
		await get_tree().process_frame
	await frames(5)
	if not check(not menu.get_node("%LogInButton").disabled, "enabled setup control"): return
	menu.get_node("%LogInButton").pressed.emit()
	await frames(4)
	while not is_instance_valid(menu._backup_app_instance):
		if not check(Time.get_ticks_msec()<end,"Backup opening deadline"): return
		await get_tree().process_frame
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
	print("SETUP_LOAD ",is_instance_valid(app)," ",get_tree().current_scene.scene_file_path)
	bridge = get_tree().root.get_node("DialogicBridge")
	var target: String = proof.saved_native.line_id
	while not bridge.has_active_playback() or bridge._runtime_adapter.current_line_id()!=target or not bridge.is_current_line_presentation_acknowledged():
		if not check(Time.get_ticks_msec()<end,"caption deadline"): return
		await get_tree().process_frame
	await frames(3)
	host=get_tree().current_scene
	caption=get_tree().root.get_node("SceneRouter")._production_pause._find_caption(get_tree().root)
	var caret: Button = host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer")
	var audio := get_tree().root.get_node("AudioManager")
	var player: AudioStreamPlayer = audio._playback_port._players[audio._music_player]
	var playback := player.get_stream_playback()
	var music: Dictionary=audio.get_semantic_audio_context()
	var session: Dictionary=bridge.capture_reading_checkpoint(false)
	var profile: Dictionary=get_tree().root.get_node("ProfileManager").get_profile_snapshot().duplicate(true)
	var pos := player.get_playback_position()
	if not check(player.playing and not get_tree().paused and caption.caption_text.is_visible_in_tree(),"saved scene visible with music"): return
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
		if not check(not get_tree().paused and bridge.capture_reading_checkpoint(false)==session,"reading checkpoint preserved"): return
		if action in ["open","reopen"]:
			var names := []
			for button in desk.launcher_buttons.values():
				if button.is_visible_in_tree(): names.append(button.accessibility_name)
			if not check(names==["Minesweeper","Contacts","Shop","Backup","Settings","Log out"],"launcher names"): return
		if action=="close" and not check(get_tree().root.gui_get_focus_owner()==caret and bridge._runtime_adapter.current_line_id()==target,"focus and caption restored"): return
	var mine: Control = desk._cached_app_windows[&"minesweeper"]
	var panel: Control = mine.panel
	var worksheet: Control = panel.worksheet
	if not check(worksheet.view_controls.get_parent()==desk.app_footer_slot and worksheet.view_controls.is_visible_in_tree(),"external footer visible"): return
	var rect := Rect2i(panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,panel.size))
	var pixels := get_tree().root.get_texture().get_image().get_region(rect)
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(pixels.get_data())
	print("PANEL_SHA ",sha.finish().hex_encode())
	desk.configure_clock(func(): return {"hour":12,"minute":34,"second":0})
	await frames(3)
	await RenderingServer.frame_post_draw
	var before_marker: Image = get_tree().root.get_texture().get_image()
	var full_digest := HashingContext.new()
	full_digest.start(HashingContext.HASH_SHA256)
	full_digest.update(before_marker.get_data())
	print("FRAME_SHA ",full_digest.finish().hex_encode())
	var controls: Array = []
	var routes: Array = []
	for widget: Control in worksheet.zoom_controls:
		controls.append([str(widget.get_global_rect()),widget.accessibility_name, str(widget.focus_next),str(widget.focus_previous)])
		for route: NodePath in [widget.focus_next,widget.focus_previous]:
			var target_control := widget.get_node_or_null(route) as Control
			if not check(target_control != null and target_control.is_visible_in_tree() and target_control.focus_mode != Control.FOCUS_NONE,"reachable footer focus target"): return
			var action: Variant = panel.dock.buttons.find_key(target_control)
			routes.append([str(action) if action != null else str(target_control.name),target_control.get_class(),target_control.accessibility_name])
	print("FOOTER_CONTROLS ", JSON.stringify(controls))
	print("FOOTER_ROUTES ", JSON.stringify(routes))
	var marker := ColorRect.new()
	marker.name = "BenchmarkPanelFootprint"
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.z_index = 4095
	marker.size = panel.size
	marker.color = Color.RED
	panel.add_child(marker)
	await frames(2)
	await RenderingServer.frame_post_draw
	var red_image := get_tree().root.get_texture().get_image()
	marker.color = Color.GREEN
	await frames(2)
	await RenderingServer.frame_post_draw
	var green_image := get_tree().root.get_texture().get_image()
	marker.free()
	var minimum := before_marker.get_size()
	var maximum := Vector2i(-1,-1)
	var count := 0
	for y in before_marker.get_height():
		for x in before_marker.get_width():
			var red := red_image.get_pixel(x,y)
			if red.r < 0.9 or red.g > 0.1 or red.b > 0.1: continue
			var green := green_image.get_pixel(x,y)
			if green.g < 0.9 or green.r > 0.1 or green.b > 0.1: continue
			minimum = minimum.min(Vector2i(x,y))
			maximum = maximum.max(Vector2i(x,y))
			count += 1
	if not check(count>100000,"visible panel footprint"): return
	var footprint := Rect2i(minimum, maximum-minimum+Vector2i.ONE)
	print("FOOTPRINT ",JSON.stringify([str(before_marker.get_size()),str(footprint),count,footprint.get_area()]))
	for minute in [34,35]:
		desk.configure_clock(func(): return {"hour":12,"minute":minute,"second":0})
		await frames(2)
		await RenderingServer.frame_post_draw
		var original := before_marker if minute == 34 else get_tree().root.get_texture().get_image()
		var restored := get_tree().root.get_texture().get_image()
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(original.get_region(footprint).get_data())
		var before_sha := digest.finish().hex_encode()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(restored.get_region(footprint).get_data())
		var after_sha := digest.finish().hex_encode()
		if not check(before_sha==after_sha,"board restored after calibration"): return
		print("BOARD_SHA ",minute," ",after_sha)
	var focus := get_tree().root.gui_get_focus_owner()
	print("PANEL_LAYOUT ",JSON.stringify([str(rect),str(worksheet._band),str(panel.dock.position),worksheet.cell_size_menu.accessibility_name,str(focus.get_path()) if is_instance_valid(focus) else "",worksheet.grid.cell_nodes.size()]))
	if not check(player.get_playback_position()>pos,"music clock advanced"): return
	if not check(get_tree().root.get_node("ProfileManager").get_profile_snapshot()==profile,"profile preserved"): return
	if not check(FileAccess.get_sha256("user://saves/slot_2.json")==proof.slot_sha256,"slot preserved"): return
	var autosave := FileAccess.get_sha256("user://saves/autosave.json") if FileAccess.file_exists("user://saves/autosave.json") else ""
	if not check(autosave==proof.autosave_sha256,"autosave preserved"): return
	RenderingServer.frame_post_draw.disconnect(on_draw)
	await measure_gestures(worksheet.grid)
	if broken: return
	var output := FileAccess.open(OS.get_environment("DWM_RELEASE_GESTURES"), FileAccess.WRITE)
	output.store_string(JSON.stringify({"template":OS.has_feature("template"),"editor":OS.has_feature("editor"),"save":proof.slot_sha256,"cancel":cancelled_us,"checks":checks,"gestures":samples,"routes":routes,"cells":worksheet.grid.cell_nodes.size()}))
	output.close()
	print("DESKTOP_PASS")
	get_tree().root.get_node("ApplicationBootstrap").request_quit()
