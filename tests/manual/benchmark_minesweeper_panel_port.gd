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


func test_action_history_checks() -> void:
	const REDUCER := preload("res://scripts/domain/minesweeper/MinesweeperBoardReducer.gd")
	const SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")
	const REGISTER := preload("res://scripts/application/minesweeper/MinesweeperRegisterQuery.gd")
	var layout := {"schema_version": 1, "width": 4, "height": 4, "mine_indices": [2, 3, 10], "mine_count": 3}
	var board: Dictionary = REDUCER.first_reveal(layout, 4).value.board
	for sample in 384:
		board = REDUCER.set_flag(board, 6, sample % 2 == 0, "move-%08d" % sample).value.board
		var snapshot := {"board": {"board": board}}
		var checked: Dictionary
		var metrics: Dictionary
		var start := Time.get_ticks_usec()
		for repeat in 4:
			checked = SCHEMA.check_board(board)
		var validated := Time.get_ticks_usec()
		for repeat in 4:
			metrics = REGISTER.retained_metrics(snapshot)
		var elapsed := Time.get_ticks_usec() - validated
		assert_true(checked.ok)
		assert_true(metrics.ok)
		assert_eq(metrics.value.no_flag, "lost")
		print("sample=%d validation_us=%d metrics_us=%d sha256=%s" % [
			sample, validated - start, elapsed, JSON.stringify(metrics).sha256_text()])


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


func test_board_score_and_frozen_counts() -> void:
	const PERFORMANCE := preload("res://scripts/domain/minesweeper/BoardPerformance.gd")
	const SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")
	const READ_ONLY := preload("res://scripts/domain/ReadOnlyData.gd")
	const MINES := {8: 10, 16: 40, 18: 36, 22: 99}
	const SCORES := {8: 15, 16: 168, 18: 7, 22: 350}
	for width: int in MINES:
		var mines := {}
		for i in MINES[width]:
			mines[(i * 37) % (width * width)] = true
		var counts := SCHEMA.adjacency_counts(mines, width, width)
		var board := {"width": width, "height": width, "adjacency_counts": counts, "mine_indices": mines.keys()}
		READ_ONLY.freeze(board)
		for sample in 12:
			var start := Time.get_ticks_usec()
			var score := 0
			for i in 500:
				score = PERFORMANCE.three_bv(board)
			var score_us := Time.get_ticks_usec() - start
			var checked := 0
			start = Time.get_ticks_usec()
			for i in 2000:
				if READ_ONLY.containers_are_read_only(counts): checked += 1
			var check_us := Time.get_ticks_usec() - start
			assert_eq(score, SCORES[width])
			assert_eq(checked, 2000)
			print("width=%d sample=%d score=%d score_us=%d check_us=%d" % [width, sample, score, score_us, check_us])
