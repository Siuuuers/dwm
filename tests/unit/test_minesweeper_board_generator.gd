extends "res://addons/gut/test.gd"

const PROBE := preload("res://tests/support/DynamicScriptProbe.gd")
const GENERATOR := preload("res://scripts/domain/minesweeper/MinesweeperBoardGenerator.gd")
const REDUCER := preload("res://scripts/domain/minesweeper/MinesweeperBoardReducer.gd")
const PREPARATION := preload("res://scripts/domain/minesweeper/MinesweeperPreparationState.gd")
const KERNEL := preload("res://scripts/domain/minesweeper/MinesweeperGeneratorKernel.gd")
const RNG := preload("res://scripts/domain/minesweeper/DeterministicRng32.gd")


# ---- Step 4.1 parse proof ----

func test_generator_and_preparation_scripts_load() -> void:
	for path: String in [
		"res://scripts/domain/minesweeper/MinesweeperBoardGenerator.gd",
		"res://scripts/domain/minesweeper/MinesweeperPreparationState.gd",
	]:
		var loaded: Dictionary = PROBE.load_script(path)
		assert_true(loaded.get("ok", false), "%s must load" % path)


# ---- shared BoardSpec / kernel-spec builders ----

func _board_spec(width: int, height: int, base_mine_count: int, pressure: int, penalty: int,
		capability_ids: Array[String], nonce_suffix: String, board_kind: String = "solo_challenge") -> Dictionary:
	var raw_extra: int = floori(float(pressure) / 3.0) + penalty
	return {
		"schema_version": 1, "board_kind": board_kind, "board_token": "token-" + nonce_suffix,
		"board_token_receipt_id": "receipt-token-" + nonce_suffix, "difficulty_id": "bg_test",
		"width": width, "height": height, "base_mine_count": base_mine_count,
		"pressure": pressure, "penalty_points_today": penalty, "raw_extra_mines": raw_extra,
		"requested_mine_count": base_mine_count + raw_extra, "capability_ids": capability_ids,
		"placement_stream_id": "minesweeper_placement_v1", "placement_nonce": "bg-placement-" + nonce_suffix,
		"placement_nonce_receipt_id": "receipt-placement-" + nonce_suffix,
		"debug_stream_id": "minesweeper_debug_v1", "debug_nonce": "bg-debug-" + nonce_suffix,
		"debug_nonce_receipt_id": "receipt-debug-" + nonce_suffix,
		"explosion_stream_id": "minesweeper_explosion_v1", "explosion_nonce": "bg-explosion-" + nonce_suffix,
		"explosion_nonce_receipt_id": "receipt-explosion-" + nonce_suffix,
		"generator_version": "dwm_generator_v1", "verifier_version": "visible_deduction_v1",
	}


# ---- materialize_first_reveal(): validation ----

func test_materialize_first_reveal_rejects_malformed_spec() -> void:
	var spec := _board_spec(5, 5, 3, 0, 0, ["first_cell_safe"], "malformed")
	spec.erase("board_token")
	var result: Dictionary = GENERATOR.materialize_first_reveal(spec, 12)
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"spec_member_set_invalid")


func test_materialize_first_reveal_rejects_out_of_range_first_cell() -> void:
	var spec := _board_spec(5, 5, 3, 0, 0, ["first_cell_safe"], "oob")
	var result: Dictionary = GENERATOR.materialize_first_reveal(spec, 99)
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"cell_index_out_of_range")


# ---- materialize_first_reveal(): happy path ----

func test_materialize_first_reveal_never_places_a_mine_on_first_cell_and_reveals_it() -> void:
	var spec := _board_spec(6, 6, 4, 0, 0, ["first_cell_safe"], "happy-path")
	var result: Dictionary = GENERATOR.materialize_first_reveal(spec, 14)
	assert_true(result.get("ok", false), JSON.stringify(result))
	var value: Dictionary = result["value"]
	var layout: Dictionary = value["layout"]
	assert_false((layout["mine_indices"] as Array).has(14))
	assert_eq(layout["mine_count"], 4)
	var board: Dictionary = value["board"]
	assert_true((board["revealed_indices"] as Array).has(14))
	assert_eq(value["mine_dispositions"].size(), 4)
	for entry: Variant in (value["mine_dispositions"] as Array):
		assert_true(["hatred", "upset", "amused"].has(String(entry)))


func test_materialize_first_reveal_reduces_extras_only_when_insufficient_capacity() -> void:
	# 4x4 board, first_cell_zero, forced corner (3 neighbors excluded) -> available=12, base=1,
	# pressure/penalty drive raw_extra_mines high enough that requested_mine_count would want more
	# extras than fit outside the exclusions.
	var spec := _board_spec(4, 4, 1, 42, 0, ["first_cell_safe", "first_cell_zero"], "extras-reduction")
	# raw_extra_mines = floor(42/3) = 14; requested_mine_count = 1+14 = 15 (the schema-valid ceiling).
	assert_eq(spec["requested_mine_count"], 15)
	var result: Dictionary = GENERATOR.materialize_first_reveal(spec, 0)
	assert_true(result.get("ok", false), JSON.stringify(result))
	var layout: Dictionary = (result["value"] as Dictionary)["layout"]
	assert_eq(layout["mine_count"], 12, "1 base + 11 available extra (12 available - 1 base)")


func test_same_spec_and_ordered_moves_reproduce_the_terminal_board() -> void:
	var spec := _board_spec(6, 6, 4, 0, 0, ["first_cell_safe"], "determinism")
	var first := GENERATOR.materialize_first_reveal(spec, 14)
	var replay := GENERATOR.materialize_first_reveal(spec, 14)
	assert_true(first.ok, str(first))
	assert_eq(replay, first)
	if not first.ok or not replay.ok: return
	var flag_cell: int = first.value.layout.mine_indices[0]
	var reveal_cell: int = first.value.layout.mine_indices[1]
	var boards: Array[Dictionary] = []
	for generated: Dictionary in [first, replay]:
		var flagged := REDUCER.set_flag(generated.value.board, flag_cell, true, "flag-1")
		assert_true(flagged.ok, str(flagged))
		if not flagged.ok: return
		var revealed := REDUCER.reveal(flagged.value.board, reveal_cell, "reveal-2")
		assert_true(revealed.ok, str(revealed))
		if not revealed.ok: return
		boards.append(revealed.value.board)
	assert_eq(boards[0].flagged_indices, [flag_cell])
	assert_eq(boards[0].exploded_index, reveal_cell)
	assert_eq(boards[0].outcome, &"exploded")
	assert_eq(boards[0].revision, 2)
	assert_eq(boards[1], boards[0])


# ---- MinesweeperPreparationState ----

func _kernel_spec_from_board_spec(board_spec: Dictionary) -> Dictionary:
	var projected: Dictionary = {}
	for key: String in KERNEL.SPEC_KEYS:
		projected[key] = board_spec[key]
	return projected


func _rng_state(stream_id: StringName, nonce: String) -> Dictionary:
	var rng := RNG.new()
	rng.seed(stream_id, nonce)
	return rng.capture()["value"]


func test_preparation_state_make_matches_kernel_begin() -> void:
	var spec := _board_spec(5, 5, 3, 0, 0, ["first_cell_safe"], "state-make")
	var kernel_spec := _kernel_spec_from_board_spec(spec)
	var placement := _rng_state(StringName(kernel_spec["placement_stream_id"]), String(kernel_spec["placement_nonce"]))
	var debug := _rng_state(StringName(kernel_spec["debug_stream_id"]), String(kernel_spec["debug_nonce"]))
	var explosion := _rng_state(StringName(kernel_spec["explosion_stream_id"]), String(kernel_spec["explosion_nonce"]))
	var made: Dictionary = PREPARATION.make(kernel_spec, 12, KERNEL.MODE_CANDIDATE_SEARCH, placement, debug, explosion)
	var begun: Dictionary = KERNEL.begin(kernel_spec, 12, KERNEL.MODE_CANDIDATE_SEARCH, placement, debug, explosion)
	assert_eq(made, begun)
	var preparation: Dictionary = made.value.preparation
	assert_same(preparation.spec, kernel_spec)
	assert_true(preparation.spec.capability_ids.is_read_only())
	assert_true(preparation.debug_rng_state.is_read_only())
	assert_eq(kernel_spec.capability_ids, ["first_cell_safe"])
	assert_false(debug.is_empty())


func test_preparation_state_validate_rejects_wrong_member_set() -> void:
	var result: Dictionary = PREPARATION.check({"status": KERNEL.STATUS_SEARCHING})
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"preparation_member_set_invalid")


func test_preparation_state_validate_rejects_rng_state_belonging_to_a_different_nonce() -> void:
	var spec := _board_spec(5, 5, 3, 0, 0, ["first_cell_safe"], "state-nonce-mismatch")
	var kernel_spec := _kernel_spec_from_board_spec(spec)
	var placement := _rng_state(StringName(kernel_spec["placement_stream_id"]), String(kernel_spec["placement_nonce"]))
	var debug := _rng_state(StringName(kernel_spec["debug_stream_id"]), String(kernel_spec["debug_nonce"]))
	var explosion := _rng_state(StringName(kernel_spec["explosion_stream_id"]), String(kernel_spec["explosion_nonce"]))
	var begun: Dictionary = KERNEL.begin(kernel_spec, 12, KERNEL.MODE_CANDIDATE_SEARCH, placement, debug, explosion)
	var frontier: Dictionary = (begun["value"] as Dictionary)["preparation"]
	var forged: Dictionary = frontier.duplicate(true)
	var forged_placement: Dictionary = (forged["placement_rng_state"] as Dictionary).duplicate(true)
	forged_placement["nonce"] = "a-different-nonce"
	forged["placement_rng_state"] = forged_placement
	var result: Dictionary = PREPARATION.check(forged)
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"preparation_rng_state_nonce_mismatch")


func test_preparation_state_advance_accepts_a_real_kernel_slice_result() -> void:
	var spec := _board_spec(6, 6, 4, 0, 0, ["first_cell_safe"], "state-advance-happy")
	var kernel_spec := _kernel_spec_from_board_spec(spec)
	var placement := _rng_state(StringName(kernel_spec["placement_stream_id"]), String(kernel_spec["placement_nonce"]))
	var debug := _rng_state(StringName(kernel_spec["debug_stream_id"]), String(kernel_spec["debug_nonce"]))
	var explosion := _rng_state(StringName(kernel_spec["explosion_stream_id"]), String(kernel_spec["explosion_nonce"]))
	var begun: Dictionary = KERNEL.begin(kernel_spec, 12, KERNEL.MODE_CANDIDATE_SEARCH, placement, debug, explosion)
	var frontier: Dictionary = (begun["value"] as Dictionary)["preparation"]
	var slice_result: Dictionary = KERNEL.advance(frontier, 36)
	var result: Dictionary = PREPARATION.check_advance(frontier, slice_result)
	assert_true(result.get("ok", false), JSON.stringify(result))


func test_preparation_state_advance_rejects_a_slice_result_with_a_drifted_spec() -> void:
	var spec := _board_spec(6, 6, 4, 0, 0, ["first_cell_safe"], "state-advance-drift")
	var kernel_spec := _kernel_spec_from_board_spec(spec)
	var placement := _rng_state(StringName(kernel_spec["placement_stream_id"]), String(kernel_spec["placement_nonce"]))
	var debug := _rng_state(StringName(kernel_spec["debug_stream_id"]), String(kernel_spec["debug_nonce"]))
	var explosion := _rng_state(StringName(kernel_spec["explosion_stream_id"]), String(kernel_spec["explosion_nonce"]))
	var begun: Dictionary = KERNEL.begin(kernel_spec, 12, KERNEL.MODE_CANDIDATE_SEARCH, placement, debug, explosion)
	var frontier: Dictionary = (begun["value"] as Dictionary)["preparation"]
	var slice_result: Dictionary = KERNEL.advance(frontier, 36)
	var tampered_result: Dictionary = slice_result.duplicate(true)
	var tampered_value: Dictionary = (tampered_result["value"] as Dictionary).duplicate(true)
	var tampered_preparation: Dictionary = (tampered_value["preparation"] as Dictionary).duplicate(true)
	var tampered_spec: Dictionary = (tampered_preparation["spec"] as Dictionary).duplicate(true)
	# Tamper a field that keeps the spec independently valid (so the drift check itself is what
	# catches this, not an earlier structural-validity rejection) and untouched by rng-state
	# cross-checking.
	tampered_spec["difficulty_id"] = "a-different-difficulty"
	tampered_preparation["spec"] = tampered_spec
	tampered_value["preparation"] = tampered_preparation
	tampered_result["value"] = tampered_value
	var result: Dictionary = PREPARATION.check_advance(frontier, tampered_result)
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"preparation_spec_drifted")


func _real_debug_board_spec(nonce_suffix: String) -> Dictionary:
	return {
		"schema_version": 1, "board_kind": "solo_challenge", "board_token": "token-" + nonce_suffix,
		"board_token_receipt_id": "receipt-token-" + nonce_suffix, "difficulty_id": "beginner",
		"width": 8, "height": 8, "base_mine_count": 10, "pressure": 0, "penalty_points_today": 0,
		"raw_extra_mines": 0, "requested_mine_count": 10,
		"capability_ids": ["first_cell_safe", "forced_no_guess"],
		"placement_stream_id": "minesweeper_placement_v1", "placement_nonce": "bg-real-placement-" + nonce_suffix,
		"placement_nonce_receipt_id": "receipt-placement-" + nonce_suffix,
		"debug_stream_id": "minesweeper_debug_v1", "debug_nonce": "bg-real-debug-" + nonce_suffix,
		"debug_nonce_receipt_id": "receipt-debug-" + nonce_suffix,
		"explosion_stream_id": "minesweeper_explosion_v1", "explosion_nonce": "bg-real-explosion-" + nonce_suffix,
		"explosion_nonce_receipt_id": "receipt-explosion-" + nonce_suffix,
		"generator_version": "dwm_generator_v1", "verifier_version": "visible_deduction_v1",
	}


func test_begin_debug_and_run_debug_slice_reach_certified_against_the_real_beginner_difficulty() -> void:
	var spec := _real_debug_board_spec("reach-certified")
	var begun: Dictionary = GENERATOR.begin_debug(spec)
	assert_true(begun.get("ok", false), JSON.stringify(begun))
	var preparation: Dictionary = (begun["value"] as Dictionary)["preparation"]
	var forced_cell: int = int(preparation["forced_cell"])
	var slices := 0
	while preparation["status"] == KERNEL.STATUS_SEARCHING and slices < 5000:
		var stepped: Dictionary = GENERATOR.run_debug_slice(preparation)
		assert_true(stepped.get("ok", false), JSON.stringify(stepped))
		var previous := preparation
		preparation = (stepped["value"] as Dictionary)["preparation"]
		assert_same(preparation.spec, previous.spec)
		assert_same(preparation.debug_rng_state, previous.debug_rng_state)
		assert_true(preparation.spec.capability_ids.is_read_only())
		assert_true(preparation.debug_rng_state.is_read_only())
		assert_true(preparation.placement_rng_state.is_read_only())
		if preparation.status == KERNEL.STATUS_SEARCHING:
			assert_same(preparation.explosion_rng_state, previous.explosion_rng_state)
		else:
			assert_gt(preparation.explosion_rng_state.draw_count, previous.explosion_rng_state.draw_count)
		assert_eq(int(preparation["forced_cell"]), forced_cell, "forced_cell must never drift")
		slices += 1
	assert_eq(preparation["status"], KERNEL.STATUS_CERTIFIED)
	if preparation["status"] != KERNEL.STATUS_CERTIFIED: return
	var candidate: Dictionary = preparation["candidate_state"]
	assert_eq(int(candidate["mine_count"]), 10)
	assert_false((candidate["mine_indices"] as Array).has(forced_cell))



func test_saved_search_continues_past_the_former_limit_in_a_single_bounded_slice() -> void:
	var begun := GENERATOR.begin_debug(_real_debug_board_spec("resume-late-search"))
	assert_true(begun.ok)
	if not begun.ok: return
	var frontier: Dictionary = begun.value.preparation
	frontier.operations_used = 1049088
	frontier.candidate_ordinal = frontier.operations_used / (frontier.spec.width * frontier.spec.height)
	var expected := KERNEL.advance(frontier, GENERATOR.SLICE_OPERATION_BUDGET)
	var advanced := GENERATOR.run_debug_slice(frontier.duplicate(true))
	assert_true(advanced.ok)
	if not advanced.ok: return
	assert_eq(advanced, expected)
	var next: Dictionary = advanced.value.preparation
	assert_gt(next.candidate_ordinal, frontier.candidate_ordinal)
	assert_gt(next.operations_used, frontier.operations_used)
	assert_lte(next.operations_used - frontier.operations_used, GENERATOR.SLICE_OPERATION_BUDGET)
	assert_eq(next.slice_sequence, frontier.slice_sequence + 1)


func test_begin_debug_and_run_debug_slice_are_deterministic_for_the_same_spec() -> void:
	var spec := _real_debug_board_spec("determinism")
	var a: Dictionary = GENERATOR.begin_debug(spec)
	var b: Dictionary = GENERATOR.begin_debug(spec)
	assert_eq(a, b)


func test_selected_debug_cell_preserves_the_draw_and_rejects_out_of_range_cells() -> void:
	var spec := _real_debug_board_spec("selected-cell")
	var random_start: Dictionary = GENERATOR.begin_debug(spec)
	assert_true(random_start.ok, str(random_start))
	if not random_start.ok: return
	var expected: Dictionary = random_start.value.preparation.duplicate(true)
	var cell_count: int = spec.width * spec.height
	expected.forced_cell = (int(expected.forced_cell) + 1) % cell_count
	var selected: Dictionary = GENERATOR.begin_debug_at_cell(spec, expected.forced_cell)
	assert_true(selected.ok, str(selected))
	if selected.ok: assert_eq(selected.value.preparation, expected)
	for outside: int in [-1, cell_count]:
		assert_eq(GENERATOR.begin_debug_at_cell(spec, outside).code, &"cell_index_out_of_range")


func test_candidate_mines_distinguish_exclusions_from_duplicate_draws() -> void:
	var spec := {"capability_ids": ["first_cell_safe", "first_cell_zero"]}
	var candidate := {"mine_count": 2, "mine_indices": [0, 24], "mine_dispositions": ["upset", "amused"]}
	assert_true(PREPARATION._validate_candidate_state(candidate, spec, 12, 5, 5).ok)
	for index in [-1, 6, 12, 18, 25]:
		candidate.mine_indices[1] = index
		var rejected := PREPARATION._validate_candidate_state(candidate, spec, 12, 5, 5)
		assert_false(rejected.ok)
		assert_eq(rejected.code, &"preparation_candidate_state_invalid")
		assert_eq(rejected.details, {"cell_index": index})
	candidate.mine_indices[1] = 0
	var repeated := PREPARATION._validate_candidate_state(candidate, spec, 12, 5, 5)
	assert_false(repeated.ok)
	assert_eq(repeated.message, "mine_indices must not repeat")
	assert_eq(repeated.details, {})
	spec.capability_ids = ["first_cell_safe"]
	candidate.mine_indices[1] = 6
	assert_true(PREPARATION._validate_candidate_state(candidate, spec, 12, 5, 5).ok)
