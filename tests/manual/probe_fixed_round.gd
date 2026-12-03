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
	await RenderingServer.frame_post_draw
	var snapshot: Dictionary = game.capture_dating_challenge_state().value.board
	assert_eq(snapshot.flagged_indices,[0])
	if not await _press(panel.dock.buttons.flag,"flag mode"): return
	var flagged_mine: int = snapshot.mine_indices[0]
	var hit_mine: int = snapshot.mine_indices[1]
	assert_false(0 in snapshot.mine_indices)
	if not await click_cell(panel,flagged_mine,"flag mine"): return
	if not await _press(panel.dock.buttons.flag,"reveal mode"): return
	if not await click_cell(panel,hit_mine,"reveal mine"): return
	var final_board: Dictionary = panel.public_view.board
	var terminal_record: Dictionary = game.capture_dating_challenge_state().value.board
	assert_eq(terminal_record.outcome,"exploded")
	assert_eq(terminal_record.exploded_index,hit_mine)
	assert_eq(final_board.cells[hit_mine].mark,"exploded")
	assert_eq(final_board.cells[flagged_mine].mark,"correct_flag")
	assert_eq(final_board.cells[0].mark,"incorrect_flag")
	assert_true(final_board.custody)
	print("TERMINAL ",JSON.stringify({"phase":panel.public_view.phase,"terminal":final_board.terminal,"hash":JSON.stringify(final_board).sha256_text()}))
	assert_true(final_board.terminal)
	assert_eq(FileAccess.get_sha256(SLOT_PATH),slot_hash)

	var owner := preload("res://scripts/application/run/DatingPhysicalOwner.gd").new()
	owner._record = {"board":terminal_record}
	var loss_view: Dictionary
	var started := Time.get_ticks_usec()
	for i: int in 250:
		loss_view = owner._project_board()
	var elapsed := Time.get_ticks_usec()-started
	assert_eq(loss_view,final_board)
	print("LOSS_VIEW ",JSON.stringify({"calls":250,"elapsed_us":elapsed,"hash":JSON.stringify(loss_view).sha256_text()}))
