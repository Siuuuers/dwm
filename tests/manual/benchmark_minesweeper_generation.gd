extends SceneTree
## Run like benchmark_no_guess.gd with Godot 4.6.3. Sample zero warms the kernel.
## Digests cover the entire batch including unfinished searches and RNG states.
const FIXTURE := preload("res://tests/unit/test_minesweeper_generator_kernel.gd")
const KERNEL := preload("res://scripts/domain/minesweeper/MinesweeperGeneratorKernel.gd")
const MINES := {8: 10, 16: 40, 22: 99}
const DIGESTS := {
	8: "53214951bd0dc26913bbdaf9aaa9aede5a9f8899110f836de44b52e4865464e5",
	16: "9282ff8daea44033b84b4dc7bb7770f51a50f57ea7edff18c59f6503eb8f3461",
	22: "f3d4cfbd0ea248cc9e151e060e368a02ec3d21cce04bcc6b8c012df885170da5",
}


func _initialize() -> void:
	if OS.get_cmdline_user_args().has("--first-reveal"):
		var boards := preload("res://tests/unit/test_minesweeper_board_generator.gd").new()
		var passed := _measure_first_reveal(boards)
		boards.free()
		quit(0 if passed else 1)
		return
	var fixture := FIXTURE.new()
	if not _measure_begin(fixture):
		fixture.free()
		quit(1)
		return
	for width: int in MINES:
		if not _measure(fixture, width):
			fixture.free()
			quit(1)
			return
	fixture.free()
	quit()


func _measure_begin(fixture: FIXTURE) -> bool:
	const EXPECTED := "accd53a52902bd7decc9f5d0e9d23717f9ac63f74ccf220691d53a7d13d5b56e"
	var spec := fixture._spec(16, 16, 40, 0, 40, ["first_cell_safe", "first_cell_zero"], "1")
	var states := fixture._fresh_states(spec)
	for sample in 8:
		var start := Time.get_ticks_usec()
		var result: Dictionary
		for i in 3000:
			result = KERNEL.begin(spec, 0, KERNEL.MODE_CANDIDATE_SEARCH,
				states.placement, states.debug, states.explosion)
			if not result.ok: return false
		var elapsed := Time.get_ticks_usec() - start
		var digest := JSON.stringify(result).sha256_text()
		if digest != EXPECTED:
			push_error("Unexpected initial frontier digest: " + digest)
			return false
		print("begin sample=%d us=%d digest=%s" % [sample, elapsed, digest])
	return true


func _measure(fixture: FIXTURE, width: int) -> bool:
	var starts: Array[Dictionary] = []
	var cells := width * width
	for i in 18:
		var spec := fixture._spec(width, width, MINES[width], 0, MINES[width],
			["first_cell_safe", "first_cell_zero"], str(i))
		var initial := fixture._begin(spec, (i * 37) % cells, KERNEL.MODE_CANDIDATE_SEARCH)
		if not initial.ok:
			push_error(str(initial))
			return false
		starts.append(initial.value.preparation)
	for sample in 9:
		var results := []
		var start := Time.get_ticks_usec()
		for frontier in starts:
			results.append(KERNEL.advance(frontier, cells * 4))
		var elapsed := Time.get_ticks_usec() - start
		var digest := JSON.stringify(results).sha256_text()
		if digest != DIGESTS[width]:
			push_error("Unexpected generator digest at width %d: %s" % [width, digest])
			return false
		print("width=%d sample=%d us=%d digest=%s" % [width, sample, elapsed, digest])
	return true


func _measure_first_reveal(fixture: Node) -> bool:
	const PORT := preload("res://scripts/application/minesweeper/MinesweeperBoardGenerationPort.gd")
	const REDUCER := preload("res://scripts/domain/minesweeper/MinesweeperBoardReducer.gd")
	const EXPECTED_BOARDS := {
		8: "8b73461af091298b303b927e6c71aeb510826a1a7e20f94a7ecab7c3dcbd7966",
		16: "1aa394624758db2f0af47b91c4bca95489bdda52e1cdec9a973e1c415b98171e",
		22: "65f5cef7c54540ae5948d47e8570534ac0ffafe5f5e41c75a15c4252a4c6ace1",
	}
	var port := PORT.new()
	for width: int in MINES:
		var specs: Array[Dictionary] = []
		for i in 128:
			var capabilities: Array[String] = ["first_cell_safe"]
			if i % 2: capabilities.append("first_cell_zero")
			specs.append(fixture._board_spec(width, width, MINES[width], 0, 0, capabilities, str(i), "desktop"))
		for sample in 9:
			var results := []
			var start := Time.get_ticks_usec()
			for i in specs.size():
				var cell := (i * 37) % (width * width)
				var generated := port.materialize(specs[i], cell)
				if not generated.ok:
					push_error(str(generated))
					return false
				var revealed := REDUCER.first_reveal(generated.value.layout, cell)
				if not revealed.ok:
					push_error(str(revealed))
					return false
				results.append(revealed.value.board)
			var elapsed := Time.get_ticks_usec() - start
			var digest := JSON.stringify(results).sha256_text()
			if digest != EXPECTED_BOARDS[width]:
				push_error("Unexpected first reveal digest: " + digest)
				return false
			print("width=%d sample=%d us=%d digest=%s" % [width, sample, elapsed, digest])
	return true
