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
	var fixture := FIXTURE.new()
	for width: int in MINES:
		if not _measure(fixture, width):
			fixture.free()
			quit(1)
			return
	fixture.free()
	quit()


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
