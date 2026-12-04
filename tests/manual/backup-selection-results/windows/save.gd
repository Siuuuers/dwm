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

func run() -> void:
	if OS.get_environment("XDG_DATA_HOME").is_empty() and OS.get_environment("APPDATA").is_empty(): quit(2);return
	var day7 := OS.get_environment("HISTORY_DAY")=="7"
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var boot = root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready: await process_frame
	var menu = current_scene
	await RenderingServer.frame_post_draw
	if day7:
		click(menu.get_node("%LogInButton"))
		while not is_instance_valid(menu._backup_app_instance): await process_frame
		var app = menu._backup_app_instance
		await RenderingServer.frame_post_draw
		click(app.drawer_buttons["slot:1"])
		await RenderingServer.frame_post_draw
		click(app.action_buttons["load"])
		await RenderingServer.frame_post_draw
		if is_instance_valid(app) and is_instance_valid(app.confirmation):click(app.confirmation.confirm_button)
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
	var line: String=bridge._runtime_adapter.current_line_id()
	if not line.begins_with("line.Day%d." % (7 if day7 else 1)): print("WRONG ",line);quit(4);return
	while caption.caption_text.revealing:await process_frame

	var pause=root.get_node("SceneRouter")._production_pause

	while not caption._save_admitted():await process_frame
	click(caption.transport_rail.get_node("Save"))
	while not pause.surface.is_visible_in_tree() or pause.surface.entered_action != &"backup":await process_frame
	var app=pause.surface._hosts[&"backup"]
	await RenderingServer.frame_post_draw
	if OS.has_environment("DRAWER_UIA"):
		var trial:=0
		for target: String in ["slot:7","quick","autosave","slot:1"]:
			var expected: Array[String]=[]
			for locator in app.drawer_buttons:expected.append(app.drawer_buttons[locator].accessibility_name)
			var path:=OS.get_environment("DRAWER_UIA").path_join(str(trial)+".json")
			var file:=FileAccess.open(path+".tmp",FileAccess.WRITE)
			file.store_string(JSON.stringify({"pid":OS.get_process_id(),"target":app.drawer_buttons[target].accessibility_name,"expected":expected}))
			file.close()
			if DirAccess.rename_absolute(path+".tmp",path)!=OK:quit(15);return
			while app.selected_locator!=target:await process_frame
			await RenderingServer.frame_post_draw
			if not app._info_text.text.begins_with(app._identity(target)) or app.action_buttons.save.disabled!=(not app._records[target].actions.save):quit(16);return
			trial+=1
		click(pause.surface._sheet_back)
		while pause.surface.visible:await process_frame
		if paused or bridge._runtime_adapter.current_line_id()!=line:quit(17);return
		await boot.request_quit()
		return
	for mode: String in ["save","load"]:
		if mode!=app.active_mode:
			click(app.mode_buttons[mode])
			await RenderingServer.frame_post_draw
		if app.active_mode!=mode:quit(13);return
		for key: String in ["slot:2","slot:5","quick","autosave","slot:4","slot:7","slot:3","slot:6","slot:1"]:
			for idle in 3: await process_frame
			await RenderingServer.frame_post_draw
			var tick:=Time.get_ticks_usec()
			click(app.drawer_buttons[key])
			var dispatch_us:=Time.get_ticks_usec()-tick
			await RenderingServer.frame_post_draw
			var drawn_us:=Time.get_ticks_usec()-tick
			if app.selected_locator!=key or root.gui_get_focus_owner()!=app.drawer_buttons[key]:print("WRONG ",key," ",app.selected_locator);quit(10);return
			var states: Dictionary={}
			for locator in app.drawer_buttons:
				var b=app.drawer_buttons[locator]
				if b.selected!=(locator==key):quit(11);return
				states[locator]=[b.selected,b.identity_label.text,b.state_label.text,b.accessibility_name,b.tooltip_text,str(b.focus_next),str(b.focus_neighbor_right)]
			var modes: Dictionary={}
			for mode_key in app.mode_buttons:
				var b=app.mode_buttons[mode_key]
				modes[mode_key]=[b.caption.text,b.accessibility_name,b.tooltip_text,b.selected,str(b.get_rect())]
			var actions: Dictionary={}
			for action in app.action_buttons:
				var b=app.action_buttons[action]
				actions[action]=[b.disabled,b.focus_mode,b.accessibility_name,b.caption.text,str(b.focus_neighbor_left)]
			var image:=root.get_texture().get_image()
			var ctx:=HashingContext.new()
			ctx.start(HashingContext.HASH_SHA256)
			ctx.update(image.get_region(Rect2i(app._body.get_global_rect()).intersection(Rect2i(Vector2i.ZERO,image.get_size()))).get_data())
			print("SELECT ", JSON.stringify({"mode":mode,"mode_labels":modes,"key":key,"dispatch_us":dispatch_us,"drawn_us":drawn_us,"line":line,"rows":states,"actions":actions,"information":app._info_text.text,"status":app.status_label.text,"pixels":ctx.finish().hex_encode()}))
		click(app.drawer_buttons["autosave"])
		await RenderingServer.frame_post_draw
		for direction in [[KEY_RIGHT,"quick"],[KEY_DOWN,"slot:3"]]:
			for pressed: bool in [true,false]:
				var event:=InputEventKey.new()
				event.keycode=direction[0]
				event.pressed=pressed
				root.push_input(event,true)
			await RenderingServer.frame_post_draw
			if app.selected_locator!=direction[1] or root.gui_get_focus_owner()!=app.drawer_buttons[direction[1]]:print("BAD KEY ",app.selected_locator);quit(14);return
			print("KEYBOARD ",JSON.stringify([mode,app.selected_locator,app._info_text.text,app.drawer_buttons[direction[1]].accessibility_name]))
	click(pause.surface._sheet_back)
	while pause.surface.visible:await process_frame
	if paused or bridge._runtime_adapter.current_line_id()!=line:quit(12);return
	await boot.request_quit()
