extends SceneTree

var gallery_resources: Array[Resource] = []
var new_account_click := 0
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
	var action_us := Time.get_ticks_usec()
	new_account_click = action_us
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
	var pause_owner = root.get_node("SceneRouter")._production_pause
	var paused_result: Dictionary = pause_owner.request_pause()
	if not paused_result.get("ok",false):
		print("PAUSE_FAILED ",paused_result)
		quit(12)
		return
	await RenderingServer.frame_post_draw
	var mode := OS.get_environment("GALLERY_PROBE")
	var paths: Array = ["res://scripts/profile/ProfileSchema.gd", "res://scripts/ui/gallery/GalleryTheme.gd", "res://scripts/ui/gallery/GalleryRecordButton.gd", "res://scripts/ui/gallery/GalleryRecordPaper.gd", "res://scripts/ui/gallery/GalleryVersionRegister.gd", "res://scripts/data/ArtManifest.gd", "res://scripts/ui/gallery/ArtworkGallery.gd", "res://scripts/ui/gallery/DialogueLibrary.gd", "res://scripts/application/ending/GalleryReplayOwner.gd", "res://scripts/ui/gallery/GalleryRecordCatalog.gd", "res://scripts/ui/LocalePresentationRoot.gd", "res://scripts/ui/LocalizedBinding.gd", "res://scripts/ui/gallery/GalleryCanvas.gd", "res://scripts/ui/gallery/GalleryReplayButton.gd", "res://scripts/ui/gallery/GalleryRecordIndex.gd"]
	if mode == "reverse": paths.reverse()
	if mode == "forward" or mode == "reverse":
		paths.append("res://scripts/ui/GalleryScene.gd")
	else:
		paths.clear()
	if mode != "normal": paths.append("res://scenes/menu/GalleryScene.tscn")
	var profile_records := []
	for path: String in paths:
		var cached := ResourceLoader.has_cached(path)
		var before := Time.get_ticks_usec()
		var res := ResourceLoader.load(path)
		var elapsed_us := Time.get_ticks_usec()-before
		if res == null:
			quit(13)
			return
		gallery_resources.append(res)
		profile_records.append([path,cached,elapsed_us])
	print("GALLERY_COST ",JSON.stringify([mode,phase_loader._active,profile_records]))
	var exit_us := Time.get_ticks_usec()
	var exit_result: Dictionary = pause_owner.request_return()
	if not exit_result.get("ok",false):
		print("EXIT_FAILED ", exit_result)
		quit(12)
		return
	while not is_instance_valid(current_scene) or not current_scene.has_node("%GalleryButton"): await process_frame
	await RenderingServer.frame_post_draw
	var returned = current_scene
	var gallery_button: Button = returned.get_node("%GalleryButton")
	var title_us := Time.get_ticks_usec()
	print("GALLERY_READY ",phase_loader.resources_ready(["res://scenes/menu/GalleryScene.tscn"]))
	click(gallery_button)
	while not is_instance_valid(returned._gallery_instance) or not returned._gallery_host.is_visible_in_tree(): await process_frame
	await RenderingServer.frame_post_draw
	var gallery_us := Time.get_ticks_usec()
	print("GALLERY_RETURN ",JSON.stringify([title_us-exit_us,gallery_us-title_us,gallery_us-exit_us, str(root.gui_get_focus_owner().name) if root.gui_get_focus_owner() else "",gallery_button.accessibility_name]))
	var gallery = returned._gallery_instance
	for idx in [1,2,0]:
		var tab: Button = gallery._gallery_tabs.get_child(idx)
		var tab_start := Time.get_ticks_usec()
		click(tab)
		await RenderingServer.frame_post_draw
		var tab_draw := Time.get_ticks_usec()
		if not tab.button_pressed or gallery._active_tab != ["records","artwork","dialogue"][idx]:
			print("INVALID TAB ",idx)
			quit(14)
			return
		print("GALLERY_TAB ",JSON.stringify([gallery._active_tab,tab.accessibility_name,str(root.gui_get_focus_owner().name) if root.gui_get_focus_owner() else "",tab_draw-tab_start]))
	await boot.request_quit()

func timed_click(button: Control, label: String) -> void:
	if label == "shop":
		print("SHOP_LOADER ",JSON.stringify([phase_loader._active, phase_loader._pending, phase_loader._phase]))
	var start := Time.get_ticks_usec()
	click(button)
	var dispatch := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	var drawn := Time.get_ticks_usec()
	if label == "open": print("THROUGH_DESKTOP_US ", drawn-new_account_click)
	print("TIMING ",JSON.stringify([label,dispatch-start,drawn-start]))
