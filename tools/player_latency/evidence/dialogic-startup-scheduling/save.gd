extends SceneTree

var watch_frames := false
var last_frame_us := 0
var frame_gaps: Array[int] = []

var phase_loader: Node
var phase_boot: Node
var last_phase := ""
var phase_changes := []
var sampling_phases := false

func record_phase() -> void:
	if not sampling_phases: return
	var key := "%s|%s|%s|%s" % [phase_loader._phase, phase_loader._active, phase_loader._runtime_install_index, phase_boot.runtime_ready]
	if key != last_phase:
		phase_changes.append([Time.get_ticks_usec(), key])
		last_phase = key

func observe_frame() -> void:
	record_phase()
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
	phase_loader = root.get_node("StartupLoader")
	phase_boot = boot
	sampling_phases = true
	Engine.set_meta("attach_trace", [])
	Engine.set_meta("script_cost", [])
	var action_us := Time.get_ticks_usec()
	watch_frames = true
	last_frame_us = action_us
	record_phase()
	print("READY_US ", action_us)
	Engine.set_meta("opening_marks", [["input",action_us]])
	click(menu.get_node("%NewAccButton"))
	while is_instance_valid(menu) and current_scene==menu:
		if is_instance_valid(menu._confirmation) and not menu._title_transition:
			confirmations+=1
			click(menu._confirmation.confirm_button)
		await process_frame
	var title_gone_us := Time.get_ticks_usec()
	var bridge = root.get_node("DialogicBridge")
	var caption
	while not is_instance_valid(caption) or not caption._history_admitted():
		await process_frame
		var pause = root.get_node("SceneRouter")._production_pause
		if is_instance_valid(pause):caption=pause._find_caption(root)
	await RenderingServer.frame_post_draw
	var elapsed := Time.get_ticks_usec()-action_us
	sampling_phases = false
	watch_frames = false
	frame_gaps.append(action_us + elapsed - last_frame_us)
	print("SCRIPT_COST ",JSON.stringify(Engine.get_meta("script_cost")))
	Engine.remove_meta("script_cost")
	print("ATTACH_TRACE ",JSON.stringify(Engine.get_meta("attach_trace")))
	Engine.remove_meta("attach_trace")
	print("GAPS ",JSON.stringify(frame_gaps))
	print("PHASES ",JSON.stringify([action_us,title_gone_us,action_us+elapsed,phase_changes]))
	print("OPEN_US ",elapsed)
	var marks: Array = Engine.get_meta("opening_marks")
	marks.append(["drawn",action_us+elapsed])
	Engine.remove_meta("opening_marks")
	var host = current_scene
	var caret: Button = host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer")
	var line: String = bridge._runtime_adapter.current_line_id()
	if line != "line.Day1.one" or confirmations != 0 or caret.disabled:
		quit(4)
		return
	var loader := root.get_node("StartupLoader")
	var warm := {}
	for path: String in boot.BACKGROUND_RESOURCES:
		warm[path.get_file()] = loader.resources_ready([path])
	print("WARM ", JSON.stringify(warm))
	await timed_click(caret, "open")
	var desktop = host.get_computer_mount().get_node_or_null("SceneComputerDesktop")
	if not host.is_computer_open() or not is_instance_valid(desktop) or not desktop.contacts_button.is_visible_in_tree():
		quit(5)
		return
	var state := []
	for key in desktop.launcher_buttons:
		var button: Button = desktop.launcher_buttons[key]
		if button.is_visible_in_tree():
			state.append([str(key),button.accessibility_name,button.disabled,button.focus_mode])
	if state.size() != 6:
		quit(6)
		return
	print("LAUNCHER ", JSON.stringify([state,str(root.gui_get_focus_owner().name)]))
	for app_id: StringName in [&"contacts", &"shop", &"minesweeper"]:
		await timed_click(desktop.launcher_buttons[app_id], str(app_id))
		if desktop._active_id != app_id or not desktop.app_scroll.is_visible_in_tree():
			print("INVALID app ", app_id," ",desktop._active_id)
			quit(7)
			return
		print("APP ", JSON.stringify([app_id,desktop.title_label.text,desktop.home_button.accessibility_name, str(root.gui_get_focus_owner().name) if root.gui_get_focus_owner() else ""]))
		await timed_click(desktop.home_button,"home_"+str(app_id))
		if desktop._active_id != &"" or not desktop.contacts_button.is_visible_in_tree():
			quit(8)
			return
	await timed_click(caret,"close")
	if host.is_computer_open() or bridge._runtime_adapter.current_line_id()!=line:
		quit(9)
		return
	await timed_click(caret,"reopen")
	if not host.is_computer_open() or not desktop.contacts_button.is_visible_in_tree():
		quit(10)
		return
	await timed_click(caret,"close_again")
	while caption.caption_text.revealing:await process_frame
	var outcome := [line,bridge._runtime_adapter.current_line_id(),caption.caption_text.get_parsed_text().sha256_text(),caption._history_admitted(),str(root.gui_get_focus_owner().name) if root.gui_get_focus_owner() else ""]
	print("OUTCOME ",JSON.stringify(outcome))
	if host.is_computer_open() or not caption._history_admitted() or outcome[2]!="a36a4358c44971b184ea5670c4470890a5bd45d228c1232287219aa1d9a8086e":
		quit(11)
		return
	await boot.request_quit()

func timed_click(button: Control, label: String) -> void:
	var start := Time.get_ticks_usec()
	click(button)
	var dispatch := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	print("TIMING ",JSON.stringify([label,dispatch-start,Time.get_ticks_usec()-start]))
