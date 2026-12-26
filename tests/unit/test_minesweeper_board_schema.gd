extends "res://addons/gut/test.gd"

# Board truth suite (Plan 02 Task 3, dwm-p2r13): MinesweeperBoardSchema validation AND
# MinesweeperBoardReducer behavioral coverage live together here per the task brief (downstream
# gates name suites by exact path -- this is the one named home for reducer cases).

const SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")
const REDUCER := preload("res://scripts/domain/minesweeper/MinesweeperBoardReducer.gd")

const VALID_SPEC := {
	"schema_version": 1,
	"board_kind": "desktop",
	"board_token": "board-token-1",
	"board_token_receipt_id": "board-token-receipt-1",
	"difficulty_id": "beginner",
	"width": 8,
	"height": 8,
	"base_mine_count": 10,
	"pressure": 3,
	"penalty_points_today": 1,
	"raw_extra_mines": 2,
	"requested_mine_count": 11,
	"capability_ids": ["first_cell_safe"],
	"placement_stream_id": "minesweeper_placement_v1",
	"placement_nonce": "placement-nonce-1",
	"placement_nonce_receipt_id": "placement-nonce-receipt-1",
	"debug_stream_id": "minesweeper_debug_v1",
	"debug_nonce": "debug-nonce-1",
	"debug_nonce_receipt_id": "debug-nonce-receipt-1",
	"explosion_stream_id": "minesweeper_explosion_v1",
	"explosion_nonce": "explosion-nonce-1",
	"explosion_nonce_receipt_id": "explosion-nonce-receipt-1",
	"generator_version": "dwm_generator_v1",
	"verifier_version": "visible_deduction_v1",
}

# 4x4 layout; cross-checked in Python (see task-3-report.md). Raw neighbor-mine counts are
# [0,1,1,1, 0,2,3,3, 0,1,0,1, 0,1,1,1], but a materialized board's adjacency_counts stores 0 for
# mine cells themselves (indices 2,3,10), giving [0,1,0,0, 0,2,3,3, 0,1,0,1, 0,1,1,1].
const LAYOUT_4X4 := {
	"schema_version": 1, "width": 4, "height": 4, "mine_indices": [2, 3, 10], "mine_count": 3,
}


# ==== MinesweeperBoardSchema.check_spec ====

func test_neighbors_keep_row_order_at_edges_and_inside_rectangles() -> void:
	for width in range(1, 6):
		for height in range(1, 6):
			for cell in range(width * height):
				var expected: Array[int] = []
				for other in range(width * height):
					if cell == other: continue
					if absi(cell % width - other % width) <= 1 and absi(cell / width - other / width) <= 1:
						expected.append(other)
				assert_eq(SCHEMA.neighbors(cell, width, height), expected,
					"cell %d on %dx%d" % [cell, width, height])


func test_validate_spec_accepts_the_frozen_shape() -> void:
	var result: Dictionary = SCHEMA.check_spec(VALID_SPEC)
	assert_true(result.get("ok", false), JSON.stringify(result))


func test_validate_spec_rejects_extra_and_missing_keys() -> void:
	var extra: Dictionary = VALID_SPEC.duplicate(true)
	extra["extra_field"] = "nope"
	assert_false(SCHEMA.check_spec(extra).get("ok", true), "extra key rejects")
	for key: String in VALID_SPEC.keys():
		var missing: Dictionary = VALID_SPEC.duplicate(true)
		missing.erase(key)
		assert_false(SCHEMA.check_spec(missing).get("ok", true), "missing %s must reject" % key)


func test_validate_spec_recomputes_raw_extra_mines() -> void:
	var bad: Dictionary = VALID_SPEC.duplicate(true)
	bad["raw_extra_mines"] = 99
	var result: Dictionary = SCHEMA.check_spec(bad)
	assert_false(result.get("ok", true), "raw_extra_mines must equal floor(pressure/3)+penalty_points_today")


func test_validate_spec_rejects_requested_mine_count_below_base() -> void:
	var bad: Dictionary = VALID_SPEC.duplicate(true)
	bad["requested_mine_count"] = 5
	assert_false(SCHEMA.check_spec(bad).get("ok", true), "requested_mine_count must never be below base_mine_count")


func test_validate_spec_rejects_requested_mine_count_above_raw_ceiling() -> void:
	var bad: Dictionary = VALID_SPEC.duplicate(true)
	bad["requested_mine_count"] = 13
	assert_false(SCHEMA.check_spec(bad).get("ok", true), "requested_mine_count must never exceed base+raw_extra_mines")


func test_validate_spec_rejects_frozen_stream_and_version_literals() -> void:
	for field: String in ["placement_stream_id", "debug_stream_id", "explosion_stream_id",
			"generator_version", "verifier_version"]:
		var bad: Dictionary = VALID_SPEC.duplicate(true)
		bad[field] = "tampered"
		assert_false(SCHEMA.check_spec(bad).get("ok", true), "%s is frozen and must reject a tampered value" % field)
		bad[field] = {}
		assert_eq(SCHEMA.check_spec(bad).code, &"spec_field_invalid", field)
		bad[field] = StringName(VALID_SPEC[field])
		assert_true(SCHEMA.check_spec(bad).ok, field)


func test_validate_spec_rejects_unknown_board_kind() -> void:
	var bad: Dictionary = VALID_SPEC.duplicate(true)
	bad["board_kind"] = "unknown_kind"
	assert_false(SCHEMA.check_spec(bad).get("ok", true))


func test_validate_spec_rejects_blank_receipt_and_nonce_fields() -> void:
	for field: String in ["board_token", "board_token_receipt_id", "difficulty_id",
			"placement_nonce", "placement_nonce_receipt_id", "debug_nonce",
			"debug_nonce_receipt_id", "explosion_nonce", "explosion_nonce_receipt_id"]:
		var bad: Dictionary = VALID_SPEC.duplicate(true)
		bad[field] = "   "
		assert_false(SCHEMA.check_spec(bad).get("ok", true), "%s must reject a blank value" % field)


# ==== MinesweeperBoardSchema.validate_layout ====

func test_validate_layout_accepts_a_matching_layout() -> void:
	var result: Dictionary = SCHEMA.validate_layout(LAYOUT_4X4, VALID_SPEC_4X4())
	assert_true(result.get("ok", false), JSON.stringify(result))
	assert_eq(result["value"]["layout"]["mine_indices"], [2, 3, 10])


func test_validate_layout_rejects_dimension_mismatch() -> void:
	var bad: Dictionary = LAYOUT_4X4.duplicate(true)
	bad["width"] = 5
	assert_false(SCHEMA.validate_layout(bad, VALID_SPEC_4X4()).get("ok", true))


func test_validate_layout_rejects_mine_count_not_matching_spec() -> void:
	var spec: Dictionary = VALID_SPEC_4X4()
	spec["requested_mine_count"] = 4
	assert_false(SCHEMA.validate_layout(LAYOUT_4X4, spec).get("ok", true))


func test_validate_layout_rejects_duplicate_and_out_of_range_mine_indices() -> void:
	var duplicate: Dictionary = LAYOUT_4X4.duplicate(true)
	duplicate["mine_indices"] = [2, 2, 10]
	assert_false(SCHEMA.validate_layout(duplicate, VALID_SPEC_4X4()).get("ok", true), "duplicate mine index rejects")

	var out_of_range: Dictionary = LAYOUT_4X4.duplicate(true)
	out_of_range["mine_indices"] = [2, 3, 99]
	assert_false(SCHEMA.validate_layout(out_of_range, VALID_SPEC_4X4()).get("ok", true), "out-of-range mine index rejects")


func test_validate_layout_recomputes_mine_count_rather_than_trusting_it() -> void:
	var bad: Dictionary = LAYOUT_4X4.duplicate(true)
	bad["mine_count"] = 999
	assert_false(SCHEMA.validate_layout(bad, VALID_SPEC_4X4()).get("ok", true),
		"a tampered redundant mine_count must be caught by recomputation, not trusted")


func test_validate_layout_canonicalizes_mine_index_order() -> void:
	var reordered: Dictionary = LAYOUT_4X4.duplicate(true)
	reordered["mine_indices"] = [10, 2, 3]
	var result: Dictionary = SCHEMA.validate_layout(reordered, VALID_SPEC_4X4())
	assert_true(result.get("ok", false), JSON.stringify(result))
	assert_eq(result["value"]["layout"]["mine_indices"], [2, 3, 10], "mine_indices must canonicalize to row-major sorted order")


func VALID_SPEC_4X4() -> Dictionary:
	var spec: Dictionary = VALID_SPEC.duplicate(true)
	spec["width"] = 4
	spec["height"] = 4
	spec["base_mine_count"] = 3
	spec["pressure"] = 0
	spec["penalty_points_today"] = 0
	spec["raw_extra_mines"] = 0
	spec["requested_mine_count"] = 3
	return spec


# ==== MinesweeperBoardSchema.check_board ====

func test_validate_board_accepts_a_board_produced_by_first_reveal() -> void:
	var board: Dictionary = _first_reveal_board()
	var result: Dictionary = SCHEMA.check_board(board)
	assert_true(result.get("ok", false), JSON.stringify(result))


func test_validate_board_rejects_revealed_flagged_overlap() -> void:
	var board: Dictionary = _first_reveal_board().duplicate()
	board["flagged_indices"] = [6]
	board["revealed_indices"] = (board["revealed_indices"] as Array) + [6]
	assert_false(SCHEMA.check_board(board).get("ok", true), "a cell cannot be both revealed and flagged")


func test_validate_board_recomputes_adjacency_rather_than_trusting_it() -> void:
	var board: Dictionary = _first_reveal_board().duplicate()
	var tampered: Array = (board["adjacency_counts"] as Array).duplicate()
	tampered[0] = 7
	board["adjacency_counts"] = tampered
	assert_false(SCHEMA.check_board(board).get("ok", true), "tampered adjacency_counts must be caught by recomputation")


func test_adjacency_counts_match_neighbor_mines_on_narrow_and_rectangular_boards() -> void:
	for shape: Vector2i in [Vector2i(1, 5), Vector2i(5, 1), Vector2i(3, 3), Vector2i(6, 4)]:
		var cells := shape.x * shape.y
		for index in cells:
			var mines := {}
			mines[index] = true
			mines[(index + 1) % cells] = true
			var counts := SCHEMA.adjacency_counts(mines, shape.x, shape.y)
			for cell in cells:
				var expected := 0
				if not mines.has(cell):
					for neighbor in SCHEMA.neighbors(cell, shape.x, shape.y):
						if mines.has(neighbor): expected += 1
				assert_eq(counts[cell], expected)


func test_saved_adjacency_accepts_whole_numbers_and_reports_first_bad_cell() -> void:
	var board: Dictionary = JSON.parse_string(JSON.stringify(_first_reveal_board()))
	assert_true(SCHEMA.check_board(board).ok)
	board.adjacency_counts[13] = 7
	for invalid: Variant in [true, "1", 1.00000000001, null, [], {}, NAN, INF]:
		board.adjacency_counts[1] = invalid
		var result := SCHEMA.check_board(board)
		assert_eq(result.code, &"board_adjacency_mismatch")
		assert_eq(result.details.cell_index, 1)


func test_saved_cell_indices_accept_whole_numbers_and_reject_mixed_duplicates() -> void:
	var board := _first_reveal_board().duplicate()
	board.mine_indices = [2.0, 3, 10.0]
	assert_true(SCHEMA.check_board(board).ok)
	for invalid: Variant in [2, 2.0, 3.5, -1.0, 16.0, true, "3", null, NAN, INF]:
		board.mine_indices[1] = invalid
		var result := SCHEMA.check_board(board)
		assert_eq(result.code, &"board_field_invalid")
		assert_eq(result.details.field, "mine_indices")


func test_saved_integer_clues_and_outcome_keep_their_types() -> void:
	var saved := preload("res://scripts/validation/StrictJson.gd").parse_object(JSON.stringify(_first_reveal_board()))
	assert_true(saved.ok)
	var board: Dictionary = saved.value
	assert_false(board.adjacency_counts.is_typed())
	assert_true(board.adjacency_counts[1] is int)
	assert_true(SCHEMA.check_board(board).ok)
	for invalid: Variant in [null, true, 1, [], {}]:
		board.outcome = invalid
		var result := SCHEMA.check_board(board)
		assert_eq(result.code, &"board_outcome_mismatch")
		assert_eq(result.details.expected, &"active")
		assert_eq(result.details.actual, invalid)
	board.outcome = &"active"
	assert_true(SCHEMA.check_board(board).ok)
	board.adjacency_counts[1] = true
	assert_eq(SCHEMA.check_board(board).details.cell_index, 1)


func test_a_revealed_mine_cannot_substitute_for_a_missing_safe_cell() -> void:
	var board := _first_reveal_board().duplicate()
	board.revealed_indices = [0, 1, 2, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14]
	board.terminal = true
	board.outcome = "cleared"
	assert_eq(SCHEMA.check_board(board).code, &"board_terminal_mismatch")
	board.revealed_indices.erase(2)
	board.revealed_indices.append(15)
	assert_true(SCHEMA.check_board(board).ok)


func test_validate_board_recomputes_terminal_and_outcome_truth() -> void:
	var board: Dictionary = _first_reveal_board().duplicate()
	board["terminal"] = true
	board["outcome"] = &"cleared"
	assert_false(SCHEMA.check_board(board).get("ok", true), "phase truth is recomputed, never trusted from the caller")


func test_saved_actions_accept_whole_numbers_and_reject_type_substitutions() -> void:
	var board: Dictionary = _first_reveal_board().duplicate()
	var action := {"transaction_id": "tx-a", "kind": "reveal", "cell_index": 6.0, "revision": 1.0}
	board.actions = [action]
	board.revision = 1.0
	assert_true(SCHEMA.check_board(board).ok)
	action.kind = &"reveal"
	assert_true(SCHEMA.check_board(board).ok)
	for revision: Variant in [1.5, true, "1", null]:
		action.revision = revision
		assert_eq(SCHEMA.check_board(board).code, &"board_action_sequence_invalid")
	action.revision = 1
	for index: Variant in [0, 0.0, 15, 15.0]:
		action.cell_index = index
		assert_true(SCHEMA.check_board(board).ok)
	for index: Variant in [-1, -1.0, 16, 16.0, 6.5, false, "6", null, NAN, INF]:
		action.cell_index = index
		assert_eq(SCHEMA.check_board(board).code, &"board_action_invalid")
	action.cell_index = 6
	for id: Variant in ["", "  ", &"tx-a", 1, null]:
		action.transaction_id = id
		assert_eq(SCHEMA.check_board(board).code, &"board_action_invalid")
	action.transaction_id = "tx-a"
	action.kind = 0
	assert_eq(SCHEMA.check_board(board).code, &"board_action_invalid")


func test_validate_board_rejects_a_non_sequential_action_ledger() -> void:
	var board: Dictionary = _first_reveal_board().duplicate()
	board["actions"] = [{"transaction_id": "tx-a", "kind": &"reveal", "cell_index": 6, "revision": 5}]
	board["revision"] = 1
	assert_false(SCHEMA.check_board(board).get("ok", true), "action revisions must be sequential starting at 1")


# ==== MinesweeperBoardReducer.first_reveal: corner/edge/interior zero flood ====

func test_first_reveal_corner_zero_flood_clears_an_isolated_single_mine_board() -> void:
	var layout := {"schema_version": 1, "width": 5, "height": 5, "mine_indices": [24], "mine_count": 1}
	var result: Dictionary = REDUCER.first_reveal(layout, 0)
	assert_true(result.get("ok", false), JSON.stringify(result))
	var board: Dictionary = result["value"]["board"]
	assert_eq(board["revealed_indices"].size(), 24)
	assert_true(board["terminal"])
	assert_eq(board["outcome"], &"cleared")


func test_first_reveal_edge_zero_flood_clears_an_isolated_single_mine_board() -> void:
	var layout := {"schema_version": 1, "width": 5, "height": 5, "mine_indices": [24], "mine_count": 1}
	var result: Dictionary = REDUCER.first_reveal(layout, 2)
	assert_true(result.get("ok", false), JSON.stringify(result))
	assert_eq(result["value"]["board"]["revealed_indices"].size(), 24)


func test_first_reveal_interior_zero_flood_clears_an_isolated_single_mine_board() -> void:
	var layout := {"schema_version": 1, "width": 5, "height": 5, "mine_indices": [24], "mine_count": 1}
	var result: Dictionary = REDUCER.first_reveal(layout, 12)
	assert_true(result.get("ok", false), JSON.stringify(result))
	assert_eq(result["value"]["board"]["revealed_indices"].size(), 24)


func test_first_reveal_every_first_cell_is_safe() -> void:
	var result: Dictionary = REDUCER.first_reveal(LAYOUT_4X4, 10)
	assert_false(result.get("ok", true), "first_reveal must reject a forced cell that lands on a mine")
	assert_eq(result.get("code"), &"forced_cell_is_mine")


func test_first_reveal_partial_flood_leaves_boundary_cells_hidden() -> void:
	var board: Dictionary = _first_reveal_board()
	assert_eq(board["revealed_indices"], [0, 1, 4, 5, 8, 9, 12, 13])
	assert_eq(board["adjacency_counts"], [0, 1, 0, 0, 0, 2, 3, 3, 0, 1, 0, 1, 0, 1, 1, 1])
	assert_false(board["terminal"])
	assert_eq(board["revision"], 0)
	assert_eq(board["actions"], [])


# ==== MinesweeperBoardReducer.reveal ====

func test_reveal_a_hidden_safe_cell_without_cascade() -> void:
	var board: Dictionary = _first_reveal_board()
	var result: Dictionary = REDUCER.reveal(board, 14, "tx-reveal-14")
	assert_true(result.get("ok", false), JSON.stringify(result))
	var updated: Dictionary = result["value"]["board"]
	assert_true(updated["revealed_indices"].has(14))
	assert_eq(updated["revision"], 1)
	assert_false(updated["terminal"])


func test_reveal_a_mine_explodes() -> void:
	var board: Dictionary = _first_reveal_board()
	var result: Dictionary = REDUCER.reveal(board, 10, "tx-explode")
	assert_true(result.get("ok", false), JSON.stringify(result))
	var updated: Dictionary = result["value"]["board"]
	assert_eq(updated["exploded_index"], 10)
	assert_true(updated["terminal"])
	assert_eq(updated["outcome"], &"exploded")


func test_reveal_every_remaining_safe_cell_clears_the_board() -> void:
	var board: Dictionary = _first_reveal_board()
	for cell_index: int in [6, 7, 11, 14, 15]:
		var result: Dictionary = REDUCER.reveal(board, cell_index, "tx-clear-%d" % cell_index)
		assert_true(result.get("ok", false), JSON.stringify(result))
		board = result["value"]["board"]
	assert_true(board["terminal"])
	assert_eq(board["outcome"], &"cleared")
	assert_eq(board["revision"], 5)


func test_reveal_rejects_an_already_revealed_cell() -> void:
	var board: Dictionary = _first_reveal_board()
	var result: Dictionary = REDUCER.reveal(board, 0, "tx-again")
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"cell_already_revealed")


func test_reveal_rejects_a_flagged_cell() -> void:
	var board: Dictionary = _first_reveal_board()
	board = REDUCER.set_flag(board, 10, true, "tx-flag-10")["value"]["board"]
	var result: Dictionary = REDUCER.reveal(board, 10, "tx-reveal-flagged")
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"cell_is_flagged")


# ==== MinesweeperBoardReducer.set_flag ====

func test_set_flag_flags_and_unflags() -> void:
	var board: Dictionary = _first_reveal_board()
	var flagged_result: Dictionary = REDUCER.set_flag(board, 10, true, "tx-flag")
	assert_true(flagged_result.get("ok", false), JSON.stringify(flagged_result))
	var flagged_board: Dictionary = flagged_result["value"]["board"]
	assert_eq(flagged_board["flagged_indices"], [10])

	var unflagged_result: Dictionary = REDUCER.set_flag(flagged_board, 10, false, "tx-unflag")
	assert_true(unflagged_result.get("ok", false), JSON.stringify(unflagged_result))
	assert_eq(unflagged_result["value"]["board"]["flagged_indices"], [])


func test_next_move_shares_owned_action_history_and_detaches_loaded_records() -> void:
	var flagged: Dictionary = REDUCER.set_flag(_first_reveal_board(), 10, true, "flag").value.board
	var advanced: Dictionary = REDUCER.reveal(flagged, 14, "reveal").value.board
	assert_true(is_same(flagged.actions[0], advanced.actions[0]))
	assert_true(advanced.actions.is_read_only())
	assert_true(advanced.actions[0].is_read_only())
	assert_true(advanced.actions[1].is_read_only())
	assert_typeof(advanced.actions[1].kind, TYPE_STRING)
	assert_eq(flagged.actions.size(), 1)
	var chorded: Dictionary = REDUCER.chord(advanced, 9, "chord").value.board
	var loaded: Dictionary = preload("res://scripts/validation/StrictJson.gd").parse_object(JSON.stringify(chorded)).value
	var continued: Dictionary = REDUCER.set_flag(loaded, 10, false, "unflag").value.board
	assert_eq(continued, REDUCER.set_flag(chorded, 10, false, "unflag").value.board)
	assert_false(loaded.actions[0].is_read_only())
	loaded.actions[0].flagged = false
	assert_true(continued.actions[0].flagged)


func test_set_flag_rejects_a_revealed_cell() -> void:
	var board: Dictionary = _first_reveal_board()
	var result: Dictionary = REDUCER.set_flag(board, 0, true, "tx-flag-revealed")
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"cell_already_revealed")


# ==== MinesweeperBoardReducer.chord ====

func test_chord_with_matching_flags_reveals_the_remaining_hidden_neighbors() -> void:
	var board: Dictionary = _first_reveal_board()
	board = REDUCER.set_flag(board, 10, true, "tx-flag-10")["value"]["board"]
	var result: Dictionary = REDUCER.chord(board, 9, "tx-chord-9")
	assert_true(result.get("ok", false), JSON.stringify(result))
	var updated: Dictionary = result["value"]["board"]
	assert_true(updated["revealed_indices"].has(6))
	assert_true(updated["revealed_indices"].has(14))
	assert_false(updated["terminal"])
	var repeated: Dictionary = REDUCER.chord(updated, 9, "second-chord").value.board
	assert_eq(repeated.revealed_indices, updated.revealed_indices)
	assert_eq(repeated.revision, updated.revision + 1)


func test_chord_recomputes_counts_from_unsorted_mines_and_ignores_stale_adjacency() -> void:
	var board := _first_reveal_board().duplicate()
	board.mine_indices = [10, 3, 2]
	board.adjacency_counts = []
	var mismatch := REDUCER.chord(board, 9, "early")
	assert_eq(mismatch.code, &"chord_flag_count_mismatch")
	assert_eq(mismatch.details, {"cell_index": 9, "expected": 1, "actual": 0})
	var flagged: Dictionary = REDUCER.set_flag(board, 10, true, "flag").value.board.duplicate()
	flagged.adjacency_counts = []
	var updated: Dictionary = REDUCER.chord(flagged, 9, "chord").value.board
	assert_eq(updated.mine_indices, [2, 3, 10])
	assert_true(SCHEMA.check_board(updated).ok)
	assert_eq(board.mine_indices, [10, 3, 2])


func test_chord_rejects_a_flag_count_mismatch() -> void:
	var board: Dictionary = _first_reveal_board()
	var result: Dictionary = REDUCER.chord(board, 9, "tx-chord-mismatch")
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"chord_flag_count_mismatch")


func test_chord_with_a_misflagged_neighbor_explodes() -> void:
	var board: Dictionary = _first_reveal_board()
	board = REDUCER.set_flag(board, 6, true, "tx-flag-wrong")["value"]["board"]
	var result: Dictionary = REDUCER.chord(board, 1, "tx-chord-explode")
	assert_true(result.get("ok", false), JSON.stringify(result))
	var updated: Dictionary = result["value"]["board"]
	assert_eq(updated["exploded_index"], 2)
	assert_true(updated["terminal"])
	assert_eq(updated["outcome"], &"exploded")


func test_chord_rejects_a_zero_count_cell() -> void:
	var board: Dictionary = _first_reveal_board()
	var result: Dictionary = REDUCER.chord(board, 0, "tx-chord-zero")
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"chord_not_applicable")


# ==== duplicate transaction / stale action ====

func test_duplicate_transaction_id_with_the_same_action_is_idempotent() -> void:
	var board: Dictionary = _first_reveal_board()
	var first_result: Dictionary = REDUCER.reveal(board, 14, "tx-dup")
	var second_result: Dictionary = REDUCER.reveal(first_result["value"]["board"], 14, "tx-dup")
	assert_true(second_result.get("ok", false), JSON.stringify(second_result))
	assert_true(first_result.value.board.is_read_only())
	assert_true(first_result.value.board.revealed_indices.is_read_only())
	assert_same(second_result["value"]["board"], first_result["value"]["board"],
		"replaying the same transaction_id must return the unchanged board, never re-apply it")


func test_duplicate_transaction_id_with_a_different_action_rejects() -> void:
	var board: Dictionary = _first_reveal_board()
	var first_result: Dictionary = REDUCER.reveal(board, 14, "tx-reused")
	var conflicting: Dictionary = REDUCER.reveal(first_result["value"]["board"], 15, "tx-reused")
	assert_false(conflicting.get("ok", true))
	assert_eq(conflicting.get("code"), &"transaction_id_reused")


func test_stale_action_on_a_terminal_board_rejects() -> void:
	var board: Dictionary = _first_reveal_board()
	var exploded: Dictionary = REDUCER.reveal(board, 10, "tx-explode")["value"]["board"]
	var stale_reveal: Dictionary = REDUCER.reveal(exploded, 14, "tx-after-explosion")
	assert_false(stale_reveal.get("ok", true))
	assert_eq(stale_reveal.get("code"), &"board_terminal")
	var stale_flag: Dictionary = REDUCER.set_flag(exploded, 6, true, "tx-flag-after-explosion")
	assert_false(stale_flag.get("ok", true))
	assert_eq(stale_flag.get("code"), &"board_terminal")


# ==== exact round-trip ====

func test_board_round_trips_exactly_through_json() -> void:
	var board: Dictionary = _first_reveal_board()
	board = REDUCER.reveal(board, 14, "tx-round-trip")["value"]["board"]
	var stringified: String = JSON.stringify(board)
	var round_tripped: Dictionary = JSON.parse_string(stringified)
	var original_validated: Dictionary = SCHEMA.check_board(board)
	var round_tripped_validated: Dictionary = SCHEMA.check_board(round_tripped)
	assert_true(original_validated.get("ok", false), JSON.stringify(original_validated))
	assert_true(round_tripped_validated.get("ok", false), JSON.stringify(round_tripped_validated))
	# JSON has no int/float distinction, so a round-tripped Dictionary's whole numbers come back
	# as TYPE_FLOAT; check_board() accepts that (see _is_int_like()) but does not itself
	# re-canonicalize the values, so compare the semantic (int-cast) content here.
	assert_eq(_as_int_array(round_tripped["revealed_indices"]),
		_as_int_array(board["revealed_indices"]))
	assert_eq(_as_int_array(round_tripped["adjacency_counts"]),
		_as_int_array(board["adjacency_counts"]))


# ==== helpers ====

func _first_reveal_board() -> Dictionary:
	var result: Dictionary = REDUCER.first_reveal(LAYOUT_4X4, 4)
	return result["value"]["board"]


func _as_int_array(source: Array) -> Array[int]:
	var result: Array[int] = []
	for entry: Variant in source:
		result.append(int(entry))
	return result


func test_shared_neighbor_rows_match_board_geometry_and_survive_mutation_of_copies() -> void:
	for width: int in [8, 16, 18, 22]:
		var rows := SCHEMA.neighbor_rows(width, width)
		assert_true(rows.is_read_only())
		assert_eq(rows.size(), width * width)
		for cell in width * width:
			var expected: Array[int] = []
			for other in width * width:
				if other == cell: continue
				if absi(cell % width - other % width) <= 1 and absi(cell / width - other / width) <= 1:
					expected.append(other)
			var copy := SCHEMA.neighbors(cell, width, width)
			assert_eq(copy, expected)
			copy.clear()
			assert_true(rows[cell].is_read_only())
			assert_eq(SCHEMA.neighbor_view(cell, width, width), expected)
		assert_eq(SCHEMA.neighbor_view(width - 1, width, 1), [width - 2])


func test_neighbor_rows_are_reused_only_for_supported_squares() -> void:
	for width: int in [22, 8, 18, 16]:
		var corner := SCHEMA.neighbor_view(0, width, width)
		var rows := SCHEMA.neighbor_rows(width, width)
		assert_same(corner, rows[0])
		assert_true(SCHEMA.neighbor_rows(width, width - 1).is_empty())
		assert_true(SCHEMA.neighbor_rows(width + 1, width + 1).is_empty())
		assert_same(rows, SCHEMA.neighbor_rows(width, width))


func test_json_resume_matches_uninterrupted_moves_and_keeps_integer_history() -> void:
	var live := _first_reveal_board()
	for move: Array in [["set_flag", 10, true], ["chord", 9, false], ["set_flag", 10, false], ["reveal", 10, false]]:
		var loaded: Dictionary = JSON.parse_string(JSON.stringify(live))
		assert_true(SCHEMA.check_board(loaded).ok)
		var tx := "move-%d" % live.revision
		var resumed := REDUCER.apply_move(loaded, move[0], move[1], tx, move[2])
		assert_true(resumed.ok, str(resumed))
		if not resumed.ok: return
		live = REDUCER.apply_move(live, move[0], move[1], tx, move[2]).value.board
		assert_eq(var_to_bytes(resumed.value.board), var_to_bytes(live))
		assert_true(SCHEMA.check_board(resumed.value.board).ok)
		for entry: Dictionary in resumed.value.board.actions:
			assert_typeof(entry.cell_index, TYPE_INT)
			assert_typeof(entry.revision, TYPE_INT)
	assert_eq(live.exploded_index, 10)
	assert_eq(live.revision, 4)


func test_resume_refuses_fractional_and_duplicate_cell_indices() -> void:
	for indices: Array in [[2.5, 3, 10], [2, 2.0, 10]]:
		var loaded: Dictionary = JSON.parse_string(JSON.stringify(_first_reveal_board()))
		loaded.mine_indices = indices
		assert_false(SCHEMA.check_board(loaded).ok)
		assert_false(REDUCER.reveal(loaded, 14, "move").ok)


func test_simultaneous_chord_hits_keep_lowest_mine_across_layout_orders() -> void:
	for mines: Array in [[8, 0], [0, 8]]:
		var board: Dictionary = REDUCER.first_reveal({"width": 3, "height": 3, "mine_indices": mines}, 4).value.board
		board = REDUCER.set_flag(board, 7, true, "a").value.board
		board = REDUCER.set_flag(board, 1, true, "b").value.board
		var result: Dictionary = REDUCER.chord(board, 4, "c").value.board
		assert_eq(result.exploded_index, 0)
		assert_eq(result.revealed_indices, [0, 2, 3, 4, 5, 6, 8])
		assert_eq(result.flagged_indices, [1, 7])
		assert_eq(result.outcome, "exploded")
		assert_true(SCHEMA.check_board(result).ok)


func test_clues_are_shared_only_for_the_same_geometry_and_mines() -> void:
	var layout := {"width": 4, "height": 3, "mine_indices": [1, 8]}
	var board: Dictionary = REDUCER.first_reveal(layout, 0).value.board
	var marked: Dictionary = REDUCER.set_flag(board, 1, true, "mark").value.board
	assert_same(marked.adjacency_counts, board.adjacency_counts)
	assert_true(board.adjacency_counts.is_read_only())
	layout.width = 3
	layout.height = 4
	var reshaped: Dictionary = REDUCER.first_reveal(layout, 0).value.board
	assert_ne(reshaped.adjacency_counts, board.adjacency_counts)
	layout.mine_indices[1] = 7
	var moved: Dictionary = REDUCER.first_reveal(layout, 0).value.board
	assert_ne(moved.adjacency_counts, reshaped.adjacency_counts)
	for state: Dictionary in [board, marked, reshaped, moved]:
		assert_true(SCHEMA.check_board(state).ok)


func test_loaded_retry_preserves_bytes_without_freezing_the_input() -> void:
	var board: Dictionary = REDUCER.set_flag(_first_reveal_board(), 10, true, "mark").value.board
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(board))
	var retry := REDUCER.set_flag(loaded, 10, true, "mark")
	assert_true(retry.ok)
	assert_eq(var_to_bytes(retry.value.board), var_to_bytes(board))
	assert_true(retry.value.board.actions.is_read_only())
	assert_false(loaded.is_read_only())
	assert_eq(REDUCER.set_flag(loaded, 10, false, "mark").code, &"transaction_id_reused")
	loaded.actions[0].cell_index = 10.5
	assert_eq(REDUCER.set_flag(loaded, 10, false, "clear").code, &"board_action_invalid")
