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
	entry.grab_focus()
	var start := activate()
	var previous := start
	var mounted := -1
	var ready := -1
	var gaps: Array[float] = []
	while mounted<0 or ready<0 or previous-mounted<3000000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if mounted>=0 and previous-mounted<3000000: gaps.append((now-previous)/1000.0)
		if ready<0 and boot.runtime_ready: ready=now
		if mounted<0 and is_instance_valid(menu._gallery_instance) and menu._gallery_host.visible: mounted=now
		previous=now
	gaps.sort()
	var gt50 := gaps.filter(func(v): return v>50).size()
	var audit := {}
	if OS.get_environment("EVENT_AUDIT")=="1":
		audit = audit_events()
		if audit.is_empty(): quit(27);return
	print("GALLERY ",JSON.stringify({"audit":audit,"locale":loc,"open":(mounted-start)/1000.0,"ready_ms":(ready-start)/1000.0,"max_ms":gaps.back(),"p95_ms":gaps[ceili(gaps.size()*0.95)-1],"over_50":gt50,"frames":gaps.size()}))
	await boot.request_quit()

func audit_events() -> Dictionary:
	var cache: Array = load("res://addons/dialogic/Core/DialogicResourceUtil.gd").get_event_cache()
	var handlers: Array[String] = []
	for prototype in cache:
		handlers.append(prototype.get_script().resource_path)
	if handlers.size()!=24 or not handlers.front().ends_with("/event_end_branch.gd") or not handlers.back().ends_with("/event_text.gd"): return {}
	var days := []
	for day in range(1,8):
		var source := FileAccess.get_file_as_string("res://dialogic/timelines/authored_week/Day%d.dtl" % day)
		if source.is_empty(): return {}
		var timeline = load("res://addons/dialogic/Resources/timeline.gd").new()
		timeline.from_text(source)
		timeline.process()
		var events := []
		for event in timeline.events:
			events.append([event.get_script().resource_path, event.event_node_as_text])
		if events.size()<50: return {}
		days.append([events.size(),JSON.stringify(events).sha256_text()])
	return {"handlers":handlers, "days":days}
