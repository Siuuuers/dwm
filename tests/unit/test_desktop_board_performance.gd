extends GutTest

const PERFORMANCE := preload("res://scripts/domain/minesweeper/BoardPerformance.gd")
const DATING := preload("res://scripts/application/run/DatingChallengeRules.gd")
const REDUCER := preload("res://scripts/domain/minesweeper/MinesweeperBoardReducer.gd")
const GAME_STATE := preload("res://autoload/GameState.gd")
const REGISTER_FIXTURE := preload("res://tests/unit/test_minesweeper_register_query.gd")
const QUERY := preload("res://scripts/application/minesweeper/MinesweeperRegisterQuery.gd")
const LAYOUT := {"schema_version": 1, "width": 3, "height": 3, "mine_indices": [4], "mine_count": 1}

func _first() -> Dictionary:
	return REDUCER.first_reveal(LAYOUT, 0).value.board

func _chord_clear(extra_flag_pair: bool = false) -> Dictionary:
	var board: Dictionary = REDUCER.set_flag(_first(), 4, true, "flag").value.board
	if extra_flag_pair:
		board = REDUCER.set_flag(board, 4, false, "unflag").value.board
		board = REDUCER.set_flag(board, 4, true, "reflag").value.board
	for cell: int in [0, 1, 3, 5]:
		var result: Dictionary = REDUCER.chord(board, cell, "chord-%d" % cell)
		assert_true(result.ok, str(result))
		if not result.ok: return board
		board = result.value.board
	assert_eq(str(board.outcome), "cleared")
	return board

func test_debug_opening_preserves_player_clicks_and_no_flag_status() -> void:
	var shell: Dictionary = REDUCER.set_shell_flag({"flagged_indices": [], "actions": []}, 3, 3, 0, true, "flag").value.shell
	assert_eq(shell.flagged_indices, [0])
	MinesweeperBoardSchema.clear_debug_flags(shell)
	MinesweeperBoardSchema.clear_debug_flags(shell)
	assert_eq(shell.actions.size(), 2)
	var board: Dictionary = REDUCER.first_reveal(LAYOUT, 0, shell).value.board
	assert_eq(board.flagged_indices, [])
	assert_eq(PERFORMANCE.click_count(board), 2)
	assert_eq(QUERY.retained_metrics({"board": {"board": board}}).value.no_flag, "lost")

func test_two_openings_leave_two_numbers_to_reveal_individually() -> void:
	var layout := {"schema_version": 1, "width": 5, "height": 3, "mine_indices": [7], "mine_count": 1}
	var board: Dictionary = REDUCER.first_reveal(layout, 0).value.board
	var original := board.duplicate(true)
	assert_eq(PERFORMANCE.three_bv(board), 4)
	assert_eq(board, original)

func test_openings_connect_diagonally_and_stop_at_board_edges() -> void:
	var diagonal := REDUCER.first_reveal({"width": 4, "height": 4, "mine_indices": [3, 12]}, 0)
	assert_true(diagonal.ok)
	assert_eq(PERFORMANCE.three_bv(diagonal.value.board), 1)
	for size: Vector2i in [Vector2i(1, 5), Vector2i(5, 1)]:
		var layout := {"width": size.x, "height": size.y, "mine_indices": [2]}
		var first := REDUCER.first_reveal(layout, 0)
		assert_true(first.ok)
		var restored: Dictionary = JSON.parse_string(JSON.stringify(first.value.board))
		assert_eq(PERFORMANCE.three_bv(first.value.board), 2)
		assert_eq(PERFORMANCE.three_bv(restored), 2)

func test_exact_one_hundred_qualifies() -> void:
	var board := _chord_clear()
	assert_eq(PERFORMANCE.three_bv(board), 8)
	assert_eq(PERFORMANCE.click_count(board), 6)
	assert_almost_eq(PERFORMANCE.foresight_percent(board), 133.333333, 0.0001)
	assert_eq(PERFORMANCE.perfect_reasons(board), ["efficiency_gte_100"])
	assert_eq(DATING.perfect_reasons(board), PERFORMANCE.perfect_reasons(board))
	var exact := _chord_clear(true)
	assert_eq(PERFORMANCE.click_count(exact), 8)
	assert_eq(PERFORMANCE.foresight_percent(exact), 100.0)
	assert_eq(PERFORMANCE.perfect_reasons(exact), ["efficiency_gte_100"])

func test_flag_then_unflag_cannot_recover_no_flag_and_individual_reveals_count_first_click() -> void:
	for used_flag: bool in [false, true]:
		var board := _first()
		if used_flag:
			board = REDUCER.set_flag(board, 4, true, "flag").value.board
			board = REDUCER.set_flag(board, 4, false, "unflag").value.board
		for cell: int in [1, 2, 3, 5, 6, 7, 8]:
			board = REDUCER.reveal(board, cell, "reveal-%d" % cell).value.board
		assert_eq(PERFORMANCE.click_count(board), 10 if used_flag else 8)
		assert_eq(PERFORMANCE.perfect_reasons(board), [] if used_flag else ["efficiency_gte_100", "no_flag"])

func test_exploded_board_has_no_qualifiers_even_with_high_ratio_and_no_flags() -> void:
	var board: Dictionary = REDUCER.reveal(_first(), 4, "explode").value.board
	assert_gt(PERFORMANCE.foresight_percent(board), 100.0)
	assert_eq(PERFORMANCE.perfect_reasons(board), [])

func test_retained_and_restored_board_derive_same_register_without_adding_saved_fields() -> void:
	var fixture: Node = autofree(REGISTER_FIXTURE.new())
	fixture.gut = gut
	var snapshot: Dictionary = fixture._snapshot([4])
	snapshot.board.board = _chord_clear()
	var state: Node = autofree(GAME_STATE.new())
	state.reset_game()
	var saved: Dictionary = snapshot.duplicate(true)
	var projected: Dictionary = QUERY.desktop(snapshot, state)
	assert_true(projected.ok, str(projected))
	if not projected.ok: return
	assert_eq(projected.value.foresight, 133)
	assert_eq(projected.value.no_flag, "lost")
	var restored: Dictionary = saved.duplicate(true)
	restored.phase = "ACTIVE_SUSPENDED"
	var reprojected: Dictionary = QUERY.desktop(restored, state)
	assert_eq(reprojected.value.foresight, projected.value.foresight)
	assert_eq(reprojected.value.no_flag, projected.value.no_flag)
	assert_eq(snapshot, saved)
	assert_false(snapshot.board.board.has("three_bv"))
	assert_false(snapshot.board.board.has("click_count"))
	assert_false(snapshot.board.board.has("foresight"))

func test_display_floors_without_changing_raw_ratio() -> void:
	var board: Dictionary = REDUCER.set_flag(_first(), 4, true, "flag-display").value.board
	board = REDUCER.chord(board, 0, "chord-display").value.board
	assert_eq(PERFORMANCE.click_count(board), 3)
	assert_almost_eq(PERFORMANCE.foresight_percent(board), 266.666666, 0.0001)
	assert_eq(PERFORMANCE.display_percent(board), 266)
