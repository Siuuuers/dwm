extends SceneTree

var watch_frames := false
var last_menu_visible := true
var first_frame_samples := []
var last_frame_us := 0
var frame_gaps: Array[int] = []

func observe_frame() -> void:
	if watch_frames:
		var now := Time.get_ticks_usec()
		frame_gaps.append(now-last_frame_us)
		first_frame_samples.append([now-last_frame_us,last_menu_visible])
		last_menu_visible = is_instance_valid(current_scene) and current_scene.has_node("%NewAccButton")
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
	var title_tick := Time.get_ticks_usec()
	var wait_runtime := int(OS.get_environment("DESKTOP_ORDER")) % 2 == 1
	if wait_runtime:
		while not boot.runtime_ready: await process_frame
		await RenderingServer.frame_post_draw
	print("TITLE_READY_US ",title_tick)
	print("WAIT_POLICY ", "ready" if wait_runtime else "early")
	last_frame_us = Time.get_ticks_usec()
	watch_frames = true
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
	watch_frames = false
	print("OPEN_US ",elapsed)
	print("FRAME_SAMPLES ",JSON.stringify(first_frame_samples))
	var prototypes := []
	var util: Script = ResourceLoader.load("res://addons/dialogic/Core/DialogicResourceUtil.gd")
	for event in util.event_cache:
		prototypes.append(event.get_script().resource_path)
	print("EVENTS ",JSON.stringify(prototypes))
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
	var orders := [["contacts","shop","minesweeper"],["shop","minesweeper","contacts"],["minesweeper","contacts","shop"],["minesweeper","shop","contacts"],["shop","contacts","minesweeper"],["contacts","minesweeper","shop"]]
	var order := int(OS.get_environment("DESKTOP_ORDER"))
	print("ORDER ", order)
	for id: String in orders[order]:
		var app_id:=StringName(id)
		await timed_click(desktop.launcher_buttons[app_id], str(app_id))
		if desktop._active_id != app_id or not desktop.app_scroll.is_visible_in_tree():
			print("INVALID app ", app_id," ",desktop._active_id)
			quit(7)
			return
		print("APP ", JSON.stringify([app_id,desktop.title_label.text,desktop.home_button.accessibility_name, str(root.gui_get_focus_owner().name) if root.gui_get_focus_owner() else ""]))
		var controls := []
		for node in desktop.app_scroll.find_children("*", "BaseButton", true, false):
			if node.is_visible_in_tree():
				controls.append([node.get_class(),node.text,node.accessibility_name,node.disabled,node.focus_mode])
		print("CONTROLS ",JSON.stringify([app_id,controls]))
		var owner:=root.gui_get_focus_owner()
		print("FOCUS ",JSON.stringify([app_id,owner.get_class(),owner.accessibility_name,owner.get_index(),str(owner.position)]))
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
	for day in range(1,8):
		var path := "res://dialogic/timelines/authored_week/Day%d.dtl" % day
		var timeline = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if timeline == null:
			quit(12)
			return
		timeline.process()
		var texts := []
		for event in timeline.events:
			texts.append([event.get_script().resource_path,event.event_node_as_text,event.empty_lines_above,event.can_contain_events])
		print("WEEK ",JSON.stringify([day,texts.size(),JSON.stringify(texts).sha256_text(),timeline.as_text().sha256_text(),JSON.stringify(timeline.text_lines_indexed,"",true).sha256_text()]))
	var examples := ['audio music "res://example.ogg" [fade="1.5"]','do Example.sample(3, "abc")','setting "example" = 2']
	for example in examples:
		var event = DialogicTimeline.event_from_string(example,util.event_cache)
		event.from_text(example)
		print("EXAMPLE ",JSON.stringify([example,event.get_script().resource_path,event.to_text()]))
	var setting_script = ResourceLoader.load("res://addons/dialogic/Modules/Settings/event_setting.gd")
	var setting_event = setting_script.new()
	setting_event.from_text(examples[2])
	print("SETTING ",JSON.stringify([setting_event.name,setting_event.value,setting_event.to_text()]))
	print("LAYOUT_CACHED ",ResourceLoader.has_cached("res://addons/dialogic/Modules/Audio/audio_event_editor.gd"))
	print("ROUTE_DONE")
	await boot.request_quit()

func timed_click(button: Control, label: String) -> void:
	var loader:=root.get_node("StartupLoader")
	var path:="res://scenes/apps/MinesweeperApp.tscn"
	var ready:bool=loader.resources_ready([path])
	var active:String=loader._active
	var cached:=ResourceLoader.has_cached(path)
	var start := Time.get_ticks_usec()
	click(button)
	var dispatch := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	print("TIMING ",JSON.stringify([label,dispatch-start,Time.get_ticks_usec()-start]))
	print("CACHE ",JSON.stringify([label,ready,active,cached]))
