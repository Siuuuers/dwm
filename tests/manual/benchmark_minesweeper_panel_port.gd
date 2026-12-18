extends "res://tests/unit/test_minesweeper_panel_port.gd"


func test_repeated_active_panel_reads() -> void:
	var initial: Dictionary = port.pull()
	assert_true(initial.ok)
	if not initial.ok: return
	var active: Dictionary = port.dispatch("reveal", 0, initial.value.board.revision)
	assert_true(active.ok)
	if not active.ok: return
	for sample in 64:
		var start := Time.get_ticks_usec()
		var view: Dictionary = port.pull()
		var elapsed := Time.get_ticks_usec() - start
		assert_true(view == active)
		print("sample=%d us=%d sha256=%s" % [sample, elapsed, JSON.stringify(view).sha256_text()])


func test_fresh_board_scores() -> void:
	const PERFORMANCE := preload("res://scripts/domain/minesweeper/BoardPerformance.gd")
	const SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 351231
	for shape in [[8, 10], [16, 40], [22, 99], [22, 8], [22, 200]]:
		var width: int = shape[0]
		for sample in 84:
			var mines := {}
			while mines.size() < shape[1]:
				mines[rng.randi_range(0, width * width - 1)] = true
			var board := {
				"width": width, "height": width, "mine_indices": mines.keys(),
				"adjacency_counts": SCHEMA.adjacency_counts(mines, width, width),
			}
			var score := 0
			var start := Time.get_ticks_usec()
			for i in 12:
				score = PERFORMANCE.three_bv(board)
			var elapsed := Time.get_ticks_usec() - start
			assert_gt(score, 0)
			print("width=%d mines=%d sample=%d us=%d score=%d" % [width, shape[1], sample, elapsed, score])


func test_mounted_active_panel_refresh() -> void:
	var panel := await _mounted_panel()
	var view: Dictionary = panel.public_view
	for sample in 64:
		var start := Time.get_ticks_usec()
		var refreshed: bool = panel.refresh()
		var elapsed := Time.get_ticks_usec() - start
		assert_true(refreshed)
		assert_true(view == panel.public_view)
		print("sample=%d us=%d sha256=%s" % [sample, elapsed, JSON.stringify(panel.public_view).sha256_text()])


func test_mounted_active_panel_moves() -> void:
	await _measure_moves(64)


func test_long_active_panel_moves() -> void:
	await _measure_moves(384)


func _measure_moves(count: int) -> void:
	var panel := await _mounted_panel()
	var grid: Control = panel.worksheet.grid
	for sample in count:
		var action := &"flag" if sample % 2 == 0 else &"unflag"
		var revision: int = grid.projection.revision
		var start := Time.get_ticks_usec()
		grid.cell_action_requested.emit(action, 2, revision)
		var elapsed := Time.get_ticks_usec() - start
		assert_eq(grid.projection.revision, revision + 1)
		assert_eq(grid.projection.cells[2].mark, "flag" if action == &"flag" else "none")
		print("sample=%d us=%d sha256=%s" % [sample, elapsed, JSON.stringify(panel.public_view).sha256_text()])


func _mounted_panel() -> Control:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1024, 720)
	add_child_autofree(viewport)
	var panel: Control = PANEL.new()
	viewport.add_child(panel)
	assert_true(panel.configure("en", 100, false, &"after_hours"))
	assert_true(panel.bind(port))
	assert_true(panel.refresh())
	await get_tree().process_frame
	var grid: Control = panel.worksheet.grid
	grid.cell_action_requested.emit(&"reveal", 0, grid.projection.revision)
	assert_eq(grid.projection.revision, 1)
	return panel
