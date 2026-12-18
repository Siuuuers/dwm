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
