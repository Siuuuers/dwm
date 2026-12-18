extends "res://tests/integration/test_scene_panel_presentation_port.gd"

func test_challenge_panel_refresh() -> void:
	var panel := PANEL.new()
	add_child_autofree(panel)
	assert_true(panel.bind(_port, _command))
	assert_true(panel.open_panel())
	var first: Dictionary = _port.dispatch_scene_panel_action(_command, "reveal", 36, 0)
	assert_true(first.ok)
	if not first.ok: return
	var revision: int = first.value.board.revision
	for sample in 64:
		var action := "flag" if sample % 2 == 0 else "unflag"
		var dispatch_start := Time.get_ticks_usec()
		var result: Dictionary = _port.dispatch_scene_panel_action(_command, action, 0, revision)
		var dispatched := Time.get_ticks_usec() - dispatch_start
		assert_true(result.ok)
		if not result.ok: return
		revision = result.value.revision
		var start := Time.get_ticks_usec()
		var refreshed := panel.refresh()
		var elapsed := Time.get_ticks_usec() - start
		assert_true(refreshed)
		assert_eq(panel.public_view.board, result.value.board)
		assert_eq(panel.worksheet.grid.cell_nodes[0].public_cell.mark, "flag" if sample % 2 == 0 else "none")
		print("sample=%d refresh_us=%d dispatch_us=%d sha256=%s" % [sample, elapsed, dispatched, JSON.stringify(panel.public_view.board).sha256_text()])

func test_mounted_challenge_actions() -> void:
	var panel := PANEL.new()
	add_child_autofree(panel)
	assert_true(panel.bind(_port, _command))
	assert_true(panel.open_panel())
	panel.worksheet.cell_action_requested.emit(&"reveal", 36, 0)
	assert_eq(_fixture.authority.checkpoints.size(), 1)
	for sample in 64:
		var action := &"flag" if sample % 2 == 0 else &"unflag"
		var revision: int = panel.public_view.board.revision
		var start := Time.get_ticks_usec()
		panel.worksheet.cell_action_requested.emit(action, 0, revision)
		var elapsed := Time.get_ticks_usec() - start
		assert_eq(_fixture.authority.checkpoints.size(), sample + 2)
		assert_eq(panel.public_view.board.revision, revision + 1)
		assert_eq(panel.worksheet.grid.cell_nodes[0].public_cell.mark, "flag" if sample % 2 == 0 else "none")
		print("sample=%d action_us=%d sha256=%s" % [sample, elapsed, JSON.stringify(panel.public_view.board).sha256_text()])
