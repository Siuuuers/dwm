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

func capture_grid(grid: Control) -> Array:
	var area: Rect2=grid.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,grid.size)
	var owner=grid.get_parent()
	while owner is Control:
		if owner.clip_contents:
			area=area.intersection(owner.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,owner.size))
		owner=owner.get_parent()
	var pixels:=root.get_texture().get_image()
	var rect:=Rect2i(area).intersection(Rect2i(Vector2i.ZERO,pixels.get_size()))
	if rect.size.x<100 or rect.size.y<100:return []
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(pixels.get_region(rect).get_data())
	return [str(rect),digest.finish().hex_encode()]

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
		click(app.drawer_buttons["slot:2"])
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
	if not line.begins_with("line.Day1."): print("WRONG ",line);quit(4);return
	while caption.caption_text.revealing:await process_frame

	var host=current_scene
	var caret=host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer")
	await RenderingServer.frame_post_draw
	print("CARET ",caret.disabled," ",caret.is_visible_in_tree()," ",caret.get_global_rect())
	caret.grab_focus()
	caret.pressed.emit()
	var deadline:=Time.get_ticks_msec()+5000
	while host.get_computer_mount().get_node_or_null("SceneComputerDesktop")==null:
		if Time.get_ticks_msec()>deadline:print("DESKTOP_UNAVAILABLE ",host.is_computer_open());quit(46);return
		await process_frame
	var desk=host.get_computer_mount().get_node("SceneComputerDesktop")
	desk.launcher_buttons[&"minesweeper"].pressed.emit()
	for i in 5:await RenderingServer.frame_post_draw
	var app=desk._cached_app_windows[&"minesweeper"]
	var grid=app.panel.worksheet.grid
	var checkpoint:Dictionary=bridge.capture_reading_checkpoint(false)
	if not checkpoint.ok or not bridge.is_computer_caption_held():quit(47);return
	var cell:Control=grid.cell_nodes[0]
	var game=root.get_node("GameState")
	var source:Dictionary=game.capture_run_snapshot_input()
	if source.desktop.board.phase!="NONE" or not cell.is_visible_in_tree() or not "reveal" in grid.projection.cells[0].actions:quit(41);return
	var commands:=[]
	grid.cell_action_requested.connect(func(action,idx,rev): commands.append([str(action),idx,rev]))
	var point:=cell.get_global_transform_with_canvas()*(cell.size/2.0)
	var motion:=InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	await RenderingServer.frame_post_draw
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.button_mask=MOUSE_BUTTON_MASK_LEFT
	event.position=point
	event.global_position=point
	event.pressed=true
	var labelsBefore:=[]
	for item in grid.cell_nodes:labelsBefore.append([item.accessibility_name,item.accessibility_description])
	print("VISIBLE ",JSON.stringify([capture_grid(app.panel),JSON.stringify(labelsBefore).sha256_text()]))
	var before:=Time.get_ticks_usec()
	root.push_input(event,true)
	var dispatch:=Time.get_ticks_usec()-before
	await RenderingServer.frame_post_draw
	var drawn:=Time.get_ticks_usec()-before
	if commands.size()!=1 or commands[0][0]!="reveal" or commands[0][1]!=0:print("NO_REVEAL ",commands);quit(42);return
	var labelsReveal:=[]
	for item in grid.cell_nodes:labelsReveal.append([item.accessibility_name,item.accessibility_description])
	print("VISIBLE ",JSON.stringify([capture_grid(app.panel),JSON.stringify(labelsReveal).sha256_text()]))
	var after:Dictionary=game.capture_run_snapshot_input()
	if after.desktop.board.phase!="ACTIVE_VISIBLE" or after.gameplay.minesweeper_rounds_left!=source.gameplay.minesweeper_rounds_left-1:quit(43);return
	var board:Dictionary=after.desktop.board.board.board
	print("BOARD_CHECK ",board.revealed_indices," ",bridge._runtime_adapter.current_line_id()," ",line," ",bridge.is_computer_caption_held()," ",commands)
	if not 0 in board.revealed_indices or bridge.capture_reading_checkpoint(false)!=checkpoint or not bridge.is_computer_caption_held():quit(44);return
	var focus=root.gui_get_focus_owner()
	if focus!=grid or grid.accessibility_name.is_empty():print("FOCUS ",focus," ",grid.accessibility_name);quit(45);return
	print("FIRST_DRAW ",JSON.stringify({"dispatch":dispatch,"draw":drawn,"board":JSON.stringify(board,"",true).sha256_text(),"mines":board.mine_indices,"reveals":board.revealed_indices,"focus":str(focus.name),"accessible":grid.accessibility_name,"commands":commands,"remaining":after.gameplay.minesweeper_rounds_left,"revision":grid.projection.revision,"line":line}))
	event.pressed=false
	event.button_mask=0
	root.push_input(event,true)
	var key:=InputEventKey.new()
	key.keycode=KEY_F
	key.physical_keycode=KEY_F
	key.pressed=true
	root.push_input(key,true)
	key.pressed=false
	root.push_input(key,true)
	if grid.mode!=&"flag":quit(52);return
	var next:Control=grid.cell_nodes[1]
	point=next.get_global_transform_with_canvas()*(next.size/2.0)
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	await RenderingServer.frame_post_draw
	event.position=point
	event.global_position=point
	for i in 2:
		event.pressed=true
		event.button_mask=MOUSE_BUTTON_MASK_LEFT
		var start:=Time.get_ticks_usec()
		root.push_input(event,true)
		var elapsed:=Time.get_ticks_usec()-start
		await RenderingServer.frame_post_draw
		var frame_time:=Time.get_ticks_usec()-start
		var labelsFlag:=[]
		for item in grid.cell_nodes:labelsFlag.append([item.accessibility_name,item.accessibility_description])
		print("VISIBLE ",JSON.stringify([capture_grid(app.panel),JSON.stringify(labelsFlag).sha256_text()]))
		var snap:Dictionary=game.capture_run_snapshot_input()
		var projected:Dictionary=grid.projection.cells[1]
		var signature:=JSON.stringify(snap.desktop.board.board.board,"",true).sha256_text()
		if commands.size()!=i+2 or commands[-1][1]!=1 or snap.gameplay.minesweeper_rounds_left!=after.gameplay.minesweeper_rounds_left or bridge.capture_reading_checkpoint(false)!=checkpoint:quit(53);return
		print("FLAG ",JSON.stringify([elapsed,frame_time,commands[-1],projected.mark,next.accessibility_name,grid.projection.mine_estimate,signature]))
		event.pressed=false
		event.button_mask=0
		root.push_input(event,true)
		await RenderingServer.frame_post_draw
	var panel=app.panel
	var view:Dictionary=panel.public_view.duplicate(true)
	var initial=view.register.foresight
	var result:Dictionary=panel._measured
	for varied in [false,true]:
		var elapsed:=0
		var reused:=0
		for i in 80:
			var changed:Dictionary=view.duplicate(true)
			changed.register.foresight=i%2 if varied else initial
			var start:=Time.get_ticks_usec()
			var measured:Dictionary=panel._measure(changed,panel._locale,panel._percent,panel._large,panel._palette,panel._high_contrast,panel._colour_preset,panel._font_style,panel._day,panel._scene_presentation)
			elapsed+=Time.get_ticks_usec()-start
			if measured!=result or measured.is_empty():quit(54);return
			if is_same(result,measured):reused+=1
			result=measured
		print("LAYOUT ",JSON.stringify([varied,elapsed,80,reused]))
	caret.pressed.emit()
	var close_deadline:=Time.get_ticks_msec()+5000
	while bridge.is_computer_caption_held() or bridge._runtime_adapter.current_line_id()!=line:
		if Time.get_ticks_msec()>close_deadline:print("RETURN_FAILED ",bridge._runtime_adapter.current_line_id());quit(48);return
		await process_frame
	print("RETURNED ",line)
	await boot.request_quit()
