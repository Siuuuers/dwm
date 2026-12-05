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

const PREFETCH_PATHS := [
	"res://addons/dialogic/Modules/DefaultLayoutParts/Base_Default/default_layout_base.tscn",
	"res://art/pictures/picture1.png",
	"res://art/pictures/picture3.png",
]
var resources: Array[Resource] = []
var requested_paths: Array[String] = []
var request_info := []
var drain_us := 0

func request_assets() -> void:
	for path: String in PREFETCH_PATHS:
		var cached := ResourceLoader.has_cached(path)
		var before := Time.get_ticks_usec()
		var error := ResourceLoader.load_threaded_request(path)
		request_info.append([path,cached,error,Time.get_ticks_usec()-before])
		if error==OK: requested_paths.append(path)

var spans := []
func span(label: String, a: int, b: int) -> void:
	if origin>0 and a>=origin: spans.append([label,a-origin,b-origin])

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
		Engine.set_meta("day7_span",span)
		origin=Time.get_ticks_usec()
		load_start=origin
		stamp("load.click")
		if OS.get_environment("READ_AHEAD")=="three":request_assets()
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
	print("SPANS ",JSON.stringify(spans))
	var at_draw := []
	var drain_start := Time.get_ticks_usec()
	for path in requested_paths:
		at_draw.append(ResourceLoader.load_threaded_get_status(path))
		var resource := ResourceLoader.load_threaded_get(path)
		if not resource:quit(19);return
		resources.append(resource)
	drain_us=Time.get_ticks_usec()-drain_start
	print("READ_AHEAD ",JSON.stringify([request_info,at_draw,drain_us]))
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
	var view = root.get_node("DialogicBridge").get_current_scene_art()
	print("ART_SOURCE ",JSON.stringify(view))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var pixels:=image.get_region(Rect2i(8,8,600,210))
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(pixels.get_data())
	print("ART_PIXELS ",h.finish().hex_encode())
	print("ROUTE_DONE")
	await boot.request_quit()
