extends SceneTree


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
		if app_id == &"shop":
			var shop
			for n in desktop.find_children("*","Control",true,false):
				if n is ShopApp: shop = n;break
			if shop == null: quit(30);return
			var keys := []
			for k in shop.cards:
				if shop.cards[k].is_visible_in_tree(): keys.append(k)
			print("CATALOG ",JSON.stringify([keys,shop.page_count,shop.selected_id]))
			if keys.size()!=8: quit(31);return
			for i in [1,2,3,4,5,6,7,0,1,2,3,4,5,6,7,0]:
				var key = keys[i]
				await timed_click(shop.cards[key],"card_"+str(key))
				if shop.selected_id != key: print("SELECTION_FAILED ",key," ",shop.selected_id);quit(32);return
				print("CARD ",JSON.stringify([key,shop._name_label.text,shop._description_label.text,shop._quantity_label.text,shop._total_label.text,shop._buy_button.accessibility_name,root.gui_get_focus_owner().accessibility_name,shop.info_scroll.scroll_vertical]))
			var game=root.get_node("GameState")
			var previous: Dictionary=game.capture_run_snapshot_input().duplicate(true)
			for ids in [["crystal_stutters","inked_silk_string","letter_with_wax_seal","metronome_keepsake","pocket_calculator_keepsake","bookend_keepsake"],["lucky_charm","debug_key","supportz","missing"]]:
				var results: Array=[]
				for id in ids:
					for quantity in [1,2]:
						results.append(shop._provider.can_purchase(id,quantity).duplicate(true))
				var preview_elapsed:=0
				for cycle in 32:
					var index:=0
					for id in ids:
						for quantity in [1,2]:
							var start:=Time.get_ticks_usec()
							var actual: Dictionary=shop._provider.can_purchase(id,quantity)
							preview_elapsed+=Time.get_ticks_usec()-start
							if actual!=results[index]:quit(40);return
							index+=1
				print("ELIGIBILITY ",JSON.stringify([ids,preview_elapsed,results]))
			if previous!=game.capture_run_snapshot_input():quit(41);return
			await timed_click(desktop.home_button,"home_shop")
			if desktop._active_id != &"": quit(33);return
			await timed_click(caret,"close")
			if host.is_computer_open() or bridge._runtime_adapter.current_line_id()!=line: quit(34);return
			print("SHOP_BROWSE_DONE")
			await boot.request_quit()
			return
		await timed_click(desktop.home_button,"home_"+str(app_id))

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

