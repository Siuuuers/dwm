extends SceneTree
## After import, create .godot/phase2r_tests/bench and run from the project root.
## DWM_TEST_ROOT="$PWD/.godot/phase2r_tests/bench" godot --headless -s tests/manual/benchmark_no_guess.gd
## Compare the complete result digest across revisions before comparing timings.
const VERIFIER := preload("res://scripts/domain/minesweeper/MinesweeperNoGuessVerifier.gd")

func _initialize() -> void:
	if OS.get_cmdline_user_args().has("--isolated-room"):
		if not _measure_isolated_rooms():
			push_error("Isolated room failed certification")
			quit(1)
			return
		_finish.call_deferred()
		return
	var layouts := []
	for seed_value in 100:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var mines: Array[int] = []
		while mines.size() < 40:
			var cell := rng.randi_range(0, 255)
			if cell % 16 < 2 and cell / 16 < 2: continue
			if not mines.has(cell): mines.append(cell)
		layouts.append({"width": 16, "height": 16, "mine_indices": mines})
	const BASELINE := "dd3a8dff4103b691c694f949218dadcfb5e06a9e11bbe0d413ee413e14474163"
	for sample in 6:
		var results := []
		var start := Time.get_ticks_usec()
		for layout: Dictionary in layouts:
			results.append(VERIFIER.verify(layout, 0, 256))
		var elapsed := Time.get_ticks_usec() - start
		var certified := 0
		for result: Dictionary in results:
			if result.ok: certified += 1
			elif result.code != &"guess_required":
				push_error(str(result))
				quit(1)
				return
		var current := JSON.stringify(results).sha256_text()
		if certified != 41 or current != BASELINE:
			push_error("Unexpected certification count or proof digest on Godot 4.6.3: %d %s" % [certified, current])
			quit(1)
			return
		print("sample=%d us=%d certified=%d digest=%s" % [sample, elapsed, certified, current])
	_finish.call_deferred()


func _finish() -> void:
	await root.get_node("ApplicationBootstrap").request_quit()


func _measure_isolated_rooms() -> bool:
	for shape in [Vector2i(5, 4), Vector2i(8, 8), Vector2i(16, 16), Vector2i(22, 22)]:
		var width: int = shape.x
		var cells: int = width * shape.y
		var layout := {"width": width, "height": shape.y, "mine_indices": range(2 * width, 3 * width)}
		var proof := VERIFIER.verify(layout, 0, cells)
		if not proof.ok: return false
		print("width=%d proof=%s" % [width, proof.value.proof_trace_sha256])
		for sample in 26:
			var start := Time.get_ticks_usec()
			for i in 16:
				if not VERIFIER.check_candidate(layout, 0, cells).ok: return false
			print("width=%d sample=%d us=%d" % [width, sample, Time.get_ticks_usec() - start])
	return true
