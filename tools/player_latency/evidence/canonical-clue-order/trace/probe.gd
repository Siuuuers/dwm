extends SceneTree

const BENCH := preload("res://tools/minesweeper/BenchmarkMinesweeperGenerator.gd")
const CATALOG := preload("res://scripts/domain/minesweeper/MinesweeperBoardCatalog.gd")
const VERIFY := preload("res://scripts/domain/minesweeper/MinesweeperNoGuessVerifier.gd")

func _initialize() -> void:
	for difficulty: String in ["beginner", "intermediate", "expert"]:
		var spec: Dictionary = CATALOG.lookup("desktop_app", difficulty).value
		for seed in 3:
			for k in VERIFY.costs: VERIFY.costs[k] = 0
			var before := Time.get_ticks_usec()
			var result := BENCH.run_search_case(difficulty, spec.width, spec.height, spec.base_mine_count, "default", seed, 16777216)
			var elapsed := Time.get_ticks_usec() - before
			if not result.ok:
				printerr(result)
				quit(1)
				return
			print("BOARD_COST ", difficulty, " ", seed, " ", JSON.stringify(VERIFY.costs))
			print("BOARD_TIME ", difficulty, " ", seed, " ", elapsed, " ", JSON.stringify(result))
	quit()
