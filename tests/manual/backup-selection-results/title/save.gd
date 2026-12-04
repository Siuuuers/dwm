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
	click(menu.get_node("%LogInButton"))
	while not is_instance_valid(menu._backup_app_instance): await process_frame
	var app=menu._backup_app_instance
	var line:="title"
	await RenderingServer.frame_post_draw
	for mode: String in ["load"]:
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
	click(menu._title_home)
	while menu._title_home.visible:await process_frame
	if current_scene!=menu:quit(15);return
	await boot.request_quit()
