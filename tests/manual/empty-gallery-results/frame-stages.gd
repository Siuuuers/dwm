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
	entry.grab_focus()
	var start := activate()
	var loader := root.get_node("StartupLoader")
	var previous_state := [str(loader._phase), str(loader._active), int(loader._runtime_install_index), int(boot._runtime_stage_index)]
	var long_frames := []
	var previous := start
	var mounted := -1
	var ready := -1
	var gaps: Array[float] = []
	while mounted<0 or ready<0 or previous-mounted<3000000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var state := [str(loader._phase), str(loader._active), int(loader._runtime_install_index), int(boot._runtime_stage_index)]
		if mounted>=0 and previous-mounted<3000000:
			gaps.append((now-previous)/1000.0)
			if now-previous>50000: long_frames.append([(now-previous)/1000.0,previous_state,state])
		previous_state=state
		if ready<0 and boot.runtime_ready: ready=now
		if mounted<0 and is_instance_valid(menu._gallery_instance) and menu._gallery_host.visible: mounted=now
		previous=now
	gaps.sort()
	var gt50 := gaps.filter(func(v): return v>50).size()
	print("GALLERY ",JSON.stringify({"long_frames":long_frames,"locale":loc,"open":(mounted-start)/1000.0,"ready_ms":(ready-start)/1000.0,"max_ms":gaps.back(),"p95_ms":gaps[ceili(gaps.size()*0.95)-1],"over_50":gt50,"frames":gaps.size()}))
	await boot.request_quit()
