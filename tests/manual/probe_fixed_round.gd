extends "res://tests/integration/scene_pointer_save_load_child.gd"

func click_cell(panel: Control, index: int, action: String) -> bool:
	if not panel.worksheet.grid.focus_cell(index):
		fail_test("Cannot focus cell " + str(index))
		return false
	await get_tree().process_frame
	var control: Control = panel.worksheet.grid.cell_nodes[index]
	var pos := control.get_global_transform_with_canvas() * (control.size / 2.0)
	var revision: int = panel.public_view.board.revision
	var start := Time.get_ticks_usec()
	for down: bool in [true,false]:
		var motion := InputEventMouseMotion.new()
		motion.position = pos
		motion.global_position = pos
		motion.button_mask = 0 if down else MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(motion,true)
		var click := InputEventMouseButton.new()
		click.position = pos
		click.global_position = pos
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.pressed = down
		get_viewport().push_input(click,true)
		if down:
			await RenderingServer.frame_post_draw
			print("PRESS_DRAW ",index," ",Time.get_ticks_usec()-start)
	var dispatch := Time.get_ticks_usec() - start
	await RenderingServer.frame_post_draw
	var drawn := Time.get_ticks_usec() - start
	var board: Dictionary = panel.public_view.board
	print("MOVE ",JSON.stringify({"cell":index,"action":action,"dispatch_us":dispatch,"drawn_us":drawn,"revision":board.revision,"hash":JSON.stringify(board).sha256_text()}))
	assert_ne(board.revision,revision)
	return board.revision != revision

func check_focus(panel: Control) -> bool:
	var grid: Control = panel.worksheet.grid
	if not grid.focus_cell(0): return false
	await RenderingServer.frame_post_draw
	var draws := [0]
	for cell: Control in grid.cell_nodes:
		cell.draw.connect(func(): draws[0] += 1)
	for step: int in 12:
		var target := 1 if step % 2 == 0 else 0
		var key := KEY_RIGHT if target == 1 else KEY_LEFT
		var previous_draws: int = draws[0]
		var started := Time.get_ticks_usec()
		for down: bool in [true,false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			event.pressed = down
			get_viewport().push_input(event,true)
		await RenderingServer.frame_post_draw
		var elapsed := Time.get_ticks_usec()-started
		assert_eq(grid.focused_index,target)
		if grid.focused_index != target: return false
		var cell: Control = grid.cell_nodes[0]
		var pixels := get_viewport().get_texture().get_image()
		var rect := Rect2i(cell.get_global_transform_with_canvas()*Vector2.ZERO,cell.get_global_transform_with_canvas().get_scale()*cell.size*Vector2(2,1))
		var hash_context := HashingContext.new()
		hash_context.start(HashingContext.HASH_SHA256)
		hash_context.update(pixels.get_region(rect).get_data())
		print("FOCUS ", JSON.stringify({"index":target,"drawn_us":elapsed,"cell_draws":draws[0]-previous_draws,"pixels":hash_context.finish().hex_encode(),"label":grid.accessibility_name}))
	return true

func test_round() -> void:
	if not _start_services(): return
	var slot_hash := FileAccess.get_sha256(SLOT_PATH)
	var backup := preload("res://scripts/application/backup/BackupPresentationPort.gd").new()
	if not _ok(backup.configure(saves,"title")): return
	var prepared := backup.prepare_action("load",SLOT)
	if not _ok(prepared): return
	var result := backup.commit_action(prepared.value.token)
	assert_eq(result.get("code"),&"scene_activation_pending")
	if not await _await_ready(): return
	if not await _press(_controls(get_tree().current_scene,"CheckComputer"),"open board"): return
	var panel: Control = get_tree().current_scene.get_challenge_mount().get_node("SceneChallengePanel")
	if not await check_focus(panel): return
	var snapshot: Dictionary = game.capture_dating_challenge_state().value.board
	assert_eq(snapshot.flagged_indices,[0])
	if not await _press(panel.dock.buttons.flag,"flag mode"): return
	if not await click_cell(panel,0,"unflag"): return
	if not await _press(panel.dock.buttons.flag,"reveal mode"): return
	for index: int in range(324):
		if panel.public_view.board.terminal: break
		if index not in snapshot.mine_indices and "reveal" in panel.public_view.board.cells[index].actions:
			if not await click_cell(panel,index,"reveal"): return
	var final_board: Dictionary = panel.public_view.board
	var terminal_record: Dictionary = game.capture_dating_challenge_state().value.board
	assert_eq(terminal_record.outcome,"cleared")
	print("TERMINAL ",JSON.stringify({"phase":panel.public_view.phase,"terminal":final_board.terminal,"hash":JSON.stringify(final_board).sha256_text()}))
	assert_true(final_board.terminal)
	assert_eq(FileAccess.get_sha256(SLOT_PATH),slot_hash)
