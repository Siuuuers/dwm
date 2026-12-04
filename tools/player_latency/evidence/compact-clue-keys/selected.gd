extends SceneTree

const GEN := preload("res://scripts/domain/minesweeper/MinesweeperBoardGenerator.gd")
const CAT := preload("res://scripts/domain/minesweeper/MinesweeperBoardCatalog.gd")
const BENCH := preload("res://tools/minesweeper/BenchmarkMinesweeperGenerator.gd")

func _initialize() -> void:
	for level: String in ["beginner","intermediate","expert"]:
		var dims: Dictionary = CAT.lookup("desktop_app",level).value
		for mode: String in ["center","corner"]:
			var caps := ["first_cell_safe","forced_no_guess"]
			var spec: Dictionary = dims.duplicate()
			spec.merge({"schema_version":1,"board_kind":"desktop","difficulty_id":level,
				"board_token":"test-board","board_token_receipt_id":"test-board-receipt",
				"pressure":0,"penalty_points_today":0,"raw_extra_mines":0,"requested_mine_count":dims.base_mine_count,
				"capability_ids":caps,"generator_version":"dwm_generator_v1","verifier_version":"visible_deduction_v1"})
			for kind: String in ["placement","debug","explosion"]:
				var stream := "minesweeper_" + kind + "_v1"
				spec[kind + "_stream_id"] = stream
				spec[kind + "_nonce"] = BENCH.nonce_for(level,caps,0,stream).value
				spec[kind + "_nonce_receipt_id"] = "test-receipt-" + kind
			var slice_times := PackedInt64Array()
			var start := Time.get_ticks_usec()
			var result: Dictionary
			var slices := 0
			var cell: int = (dims.height / 2) * dims.width + dims.width / 2 if mode == "center" else dims.width * dims.height - 1
			result = GEN.begin_debug_at_cell(spec,cell)
			while result.ok and result.value.preparation.status == &"searching" and slices < 10000:
				var slice_start := Time.get_ticks_usec()
				result = GEN.run_debug_slice(result.value.preparation)
				slice_times.append(Time.get_ticks_usec() - slice_start)
				slices += 1
			var elapsed := Time.get_ticks_usec() - start
			if not result.ok or result.value.preparation.status != &"certified" or result.value.preparation.forced_cell != cell:
				printerr(result)
				quit(1)
				return
			print("SLICE_TIMES ", level, " ", mode, " ", JSON.stringify(Array(slice_times)))
			print("PUBLIC_TIME ", level, " ", mode, " ", elapsed, " ", slices, " ", JSON.stringify(result, "", true).sha256_text())
	quit()
