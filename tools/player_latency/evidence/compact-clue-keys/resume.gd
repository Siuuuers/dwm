extends SceneTree

const GEN := preload("res://scripts/domain/minesweeper/MinesweeperBoardGenerator.gd")
const CAT := preload("res://scripts/domain/minesweeper/MinesweeperBoardCatalog.gd")
const BENCH := preload("res://tools/minesweeper/BenchmarkMinesweeperGenerator.gd")

func _initialize() -> void:
	for level: String in ["expert"]:
		var dims: Dictionary = CAT.lookup("desktop_app",level).value
		for mode: String in ["debug"]:
			var caps := ["first_cell_safe"]
			if mode == "debug": caps.append("forced_no_guess")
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
			var start := Time.get_ticks_usec()
			var result: Dictionary
			var slices := 0
			if mode == "ordinary":
				var middle: int = (dims.height / 2) * dims.width + dims.width / 2
				result = GEN.materialize_first_reveal(spec,middle)
			else:
				var path := OS.get_environment("BOARD_FRONTIER_FILE")
				var phase := OS.get_environment("BOARD_FRONTIER_PHASE")
				if phase == "write":
					result = GEN.begin_debug(spec)
					if result.ok: result = GEN.run_debug_slice(result.value.preparation)
					if not result.ok or result.value.preparation.status != &"searching":
						quit(1)
						return
					var encoded := preload("res://scripts/validation/CanonicalJsonWriter.gd").stringify(result.value.preparation)
					if not encoded.ok:
						quit(1)
						return
					var file := FileAccess.open(path, FileAccess.WRITE)
					file.store_string(encoded.value)
					file.close()
					print("FRONTIER_WRITTEN ", FileAccess.get_sha256(path))
					quit()
					return
				var parsed := preload("res://scripts/validation/StrictJson.gd").parse_object(FileAccess.get_file_as_string(path))
				if not parsed.ok:
					quit(1)
					return
				result = {"ok":true,"value":{"preparation":parsed.value}}
				slices = 1
				while result.ok and result.value.preparation.status == &"searching" and slices < 10000:
					result = GEN.run_debug_slice(result.value.preparation)
					slices += 1
			var elapsed := Time.get_ticks_usec() - start
			if not result.ok or (mode == "debug" and result.value.preparation.status != &"certified"):
				printerr(result)
				quit(1)
				return
			print("PUBLIC_TIME ", level, " ", mode, " ", elapsed, " ", slices, " ", JSON.stringify(result, "", true).sha256_text())
	quit()
