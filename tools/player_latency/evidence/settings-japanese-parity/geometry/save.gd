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

	var host = current_scene
	var caret: Button = host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer")
	if OS.get_environment("PREOPEN")=="1":
		click(caret)
		await RenderingServer.frame_post_draw
		if not host.is_computer_open():quit(21);return
		click(caret)
		await RenderingServer.frame_post_draw
		if host.is_computer_open():quit(22);return
	for trial in range(1):
		for frame in 4: await process_frame
		while not caption._settings_admitted(): await process_frame
		await RenderingServer.frame_post_draw
		var start := Time.get_ticks_usec()
		click(caption.transport_rail._settings_button)
		var dispatch := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var end := Time.get_ticks_usec()
		var desktop = host.get_computer_mount().get_node_or_null("SceneComputerDesktop")
		if desktop==null or desktop._active_id!=&"settings" or not host.is_computer_open():quit(23);return
		var content = desktop._cached_app_windows[&"settings"].get_content_host()
		var first: Control = content.find_child("LanguageCategory",true,false)
		var focus=root.gui_get_focus_owner()
		if not content.is_visible_in_tree() or not first.is_visible_in_tree() or focus==null:quit(24);return
		var hash_ctx:=HashingContext.new()
		hash_ctx.start(HashingContext.HASH_SHA256)
		hash_ctx.update(root.get_texture().get_image().get_region(Rect2i(240,100,720,420)).get_data())
		print("SETTING_OPEN ",JSON.stringify({"trial":trial,"dispatch":dispatch-start,"draw":end-start,"screen":hash_ctx.finish().hex_encode(),"focus":str(focus.name),"first":first.accessibility_name,"categories":content.get_category_ids(),"line":line}))
		var categories:Array=content.get_category_ids()
		for step in range(categories.size()*2):
			var forward:bool=step<categories.size()
			var index:int=(step+1)%categories.size() if forward else posmod(-1-step+categories.size(),categories.size())
			var category:String=categories[index]
			var button:Button=content._rails[category]
			var prior:Array=[]
			for id:String in categories:
				prior.append(content._rails[id].get_theme_stylebox("normal"))
			var key:=InputEventKey.new()
			key.keycode=KEY_DOWN if forward else KEY_UP
			key.physical_keycode=key.keycode
			key.pressed=true
			var before:=Time.get_ticks_usec()
			root.push_input(key,true)
			key.pressed=false
			root.push_input(key,true)
			var sent:=Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var drawn:=Time.get_ticks_usec()
			var replaced:=0
			var names:=[]
			for j in categories.size():
				var id:String=categories[j]
				var rail:Button=content._rails[id]
				if rail.get_theme_stylebox("normal")!=prior[j]:replaced+=1
				if rail.button_pressed!=(id==category) or content._sheets[id].visible!=(id==category):quit(62);return
				names.append(rail.accessibility_name)
			if content._selected!=category or root.gui_get_focus_owner()!=button:print("BAD_FOCUS ",category," ",content._selected," ",root.gui_get_focus_owner());quit(61);return
			var hash:=HashingContext.new()
			hash.start(HashingContext.HASH_SHA256)
			var pixels:=root.get_texture().get_image()
			var area:Rect2=content.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,content.size)
			var rect:=Rect2i(area).intersection(Rect2i(Vector2i.ZERO,pixels.get_size()))
			hash.update(pixels.get_region(rect).get_data())
			print("CATEGORY ",JSON.stringify([step,category,sent-before,drawn-before,replaced,button.name,names,content.get_node("Heading/CategoryHeading").text,str(rect),hash.finish().hex_encode()]))
			var eligible:=[]
			for child in content._sheets[category].find_children("*","Control",true,false):
				if child.is_visible_in_tree() and child.focus_mode==Control.FOCUS_ALL and not (child is BaseButton and child.disabled) and not (child is Slider and not child.editable):eligible.append(child)
			for entering:bool in [true,false]:
				if not entering and eligible.is_empty():break
				var nav:=InputEventKey.new()
				nav.keycode=KEY_RIGHT if entering else KEY_ESCAPE
				nav.physical_keycode=nav.keycode
				nav.pressed=true
				var from:=Time.get_ticks_usec()
				root.push_input(nav,true)
				nav.pressed=false
				root.push_input(nav,true)
				var handled:=Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				var until:=Time.get_ticks_usec()
				var owner:Control=root.gui_get_focus_owner()
				if owner==null or content._selected!=category or not host.is_computer_open() or not content.is_visible_in_tree():print("HOST_FOCUS_FAILED ",step," ",entering," ",owner);quit(72);return
				if (entering and not eligible.is_empty() and owner!=eligible[0]) or ((not entering or eligible.is_empty()) and owner!=button):print("SHEET_FOCUS_FAILED ",step," ",entering," ",owner);quit(73);return
				var image_hash:=HashingContext.new()
				image_hash.start(HashingContext.HASH_SHA256)
				var visible_pixels:=root.get_texture().get_image().get_region(rect)
				image_hash.update(visible_pixels.get_data())
				if step==4 and entering:
					var band:=Rect2(Vector2(rect.position)+Vector2(395,280),Vector2(130,1))
					for control:Control in content.find_children("*","Control",true,false):
						if not control.is_visible_in_tree():continue
						var region:Rect2=control.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,control.size)
						if not region.intersects(band):continue
						print("BAND ",JSON.stringify([str(content.get_path_to(control)),str(region),str(control.text) if control is Label or control is Button else ""]))
				print("FOCUS_MOVE ",JSON.stringify([step,category,entering,handled-from,until-from,str(content.get_path_to(owner)),owner.accessibility_name,owner.accessibility_description,content.sheet_scroll.scroll_vertical,content.rail_scroll.scroll_vertical,image_hash.finish().hex_encode()]))
		click(caret)
		await RenderingServer.frame_post_draw
		if host.is_computer_open() or bridge._runtime_adapter.current_line_id()!=line or paused:quit(25);return
	await boot.request_quit()
