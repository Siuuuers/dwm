extends SceneTree

const V := preload("res://scripts/domain/minesweeper/MinesweeperNoGuessVerifier.gd")
const BENCH := preload("res://tests/manual/board_frontier_driver.gd")
const CAT := preload("res://scripts/domain/minesweeper/MinesweeperBoardCatalog.gd")

func _initialize() -> void:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var cases := 0
	for mask in 512:
		var mines: Array[int] = []
		for i in 9:
			if mask & (1 << i): mines.append(i)
		var layout := {"width":3,"height":3,"mine_indices":mines}
		for start in 9:
			for budget: int in [0, 2, 9]:
				var result := V.verify(layout, start, budget)
				digest.update((JSON.stringify(result, "", true) + "\n").to_utf8_buffer())
				cases += 1
	print("PROOF exhaustive ", cases, " ", digest.finish().hex_encode())
	for width: int in [14, 4]:
		var height := 1 if width == 14 else 4
		var total := width * height
		var masks: Array[int] = []
		if width == 14:
			masks.append(0)
			for a in total:
				masks.append(1 << a)
				for b in range(a + 1, total):
					masks.append((1 << a) | (1 << b))
		else:
			for i in 257: masks.append((i * 40503 + 17) % 65536)
		digest.start(HashingContext.HASH_SHA256)
		cases = 0
		for mask: int in masks:
			var mines: Array[int] = []
			for i in total:
				if mask & (1 << i): mines.append(i)
			var layout := {"width":width,"height":height,"mine_indices":mines}
			for start in total:
				var result := V.verify(layout, start, total)
				digest.update((JSON.stringify(result, "", true) + "\n").to_utf8_buffer())
				cases += 1
		print("PROOF rectangular ", width, "x", height, " ", cases, " ", digest.finish().hex_encode())
	var fixtures: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/minesweeper/verifier_cases.v1.json"))
	for r: Dictionary in fixtures.cases:
		var mines: Array[int] = []
		for i: Variant in r.mine_indices: mines.append(int(i))
		var layout := {"width":int(r.width),"height":int(r.height),"mine_indices":mines}
		var result := V.verify(layout, int(r.forced_cell), int(r.operation_budget))
		print("PROOF fixture ", r.case_id, " ", JSON.stringify(result, "", true).sha256_text(), " ", result.get("value", {}).get("proof_trace_sha256", "none"))
	for level: String in ["beginner","intermediate","expert"]:
		var spec: Dictionary = CAT.lookup("desktop_app", level).value
		for capability: String in ["default","lucky","debug","lucky_debug"]:
			var result := BENCH.run_search_case(level,spec.width,spec.height,spec.base_mine_count,capability,0,16777216)
			if not result.ok:
				printerr(result)
				quit(1)
				return
			print("PROOF frontier ", level, " ", capability, " ", JSON.stringify(result.value, "", true).sha256_text())
	quit()
