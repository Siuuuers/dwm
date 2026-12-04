extends SceneTree

var watch_frames := false
var last_frame_us := 0
var frame_gaps: Array[int] = []

func observe_frame() -> void:
	if watch_frames:
		var now := Time.get_ticks_usec()
		frame_gaps.append(now-last_frame_us)
		last_frame_us=now

func _initialize() -> void:
	process_frame.connect(observe_frame)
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
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var boot = root.get_node("ApplicationBootstrap")
	while not is_instance_valid(current_scene) or not current_scene.has_node("%NewAccButton") or current_scene.get_node("%NewAccButton").disabled: await process_frame
	var menu = current_scene
	await RenderingServer.frame_post_draw
	var confirmations := 0
	print("RUNTIME_AT_CLICK ", boot.runtime_ready)
	var action_us := Time.get_ticks_usec()
	print("READY_US ", action_us)
	Engine.set_meta("opening_marks", [["input",action_us]])
	click(menu.get_node("%NewAccButton"))
	while is_instance_valid(menu) and current_scene==menu:
		if is_instance_valid(menu._confirmation) and not menu._title_transition:
			confirmations+=1
			click(menu._confirmation.confirm_button)
		await process_frame
	var bridge = root.get_node("DialogicBridge")
	var caption
	while not is_instance_valid(caption) or not caption._history_admitted():
		await process_frame
		var pause = root.get_node("SceneRouter")._production_pause
		if is_instance_valid(pause):caption=pause._find_caption(root)
	await RenderingServer.frame_post_draw
	var elapsed := Time.get_ticks_usec()-action_us
	var marks: Array = Engine.get_meta("opening_marks")
	marks.append(["drawn",action_us+elapsed])
	Engine.remove_meta("opening_marks")
	while caption.caption_text.revealing:await process_frame
	var outcome := [bridge._runtime_adapter.current_line_id(),caption.caption_text.get_parsed_text().sha256_text(),caption._history_admitted(),caption.transport_rail.get_node("History").accessibility_name,confirmations]
	var region := root.get_texture().get_image().get_region(Rect2i(15,12,820,350))
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(region.get_data())
	print("ART ", ctx.finish().hex_encode())
	print("OUTCOME ", JSON.stringify(outcome))
	print("MARKS ", JSON.stringify(marks))
	if outcome != ["line.Day1.one","a36a4358c44971b184ea5670c4470890a5bd45d228c1232287219aa1d9a8086e",true,"History",0]:
		quit(3)
		return
	await boot.request_quit()
