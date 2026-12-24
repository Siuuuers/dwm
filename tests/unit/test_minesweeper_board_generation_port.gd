extends "res://addons/gut/test.gd"

const PORT := preload("res://scripts/application/minesweeper/MinesweeperBoardGenerationPort.gd")


func test_materialize_returns_the_coordinator_shape_deterministically_and_keeps_first_cell_safe() -> void:
	var port := PORT.new()
	var spec := _board_spec("materialize", ["first_cell_safe"])
	var first: Dictionary = port.materialize(spec, 9)
	var replay: Dictionary = port.materialize(spec, 9)

	assert_true(first.get("ok", false), JSON.stringify(first))
	assert_eq(first, replay)
	assert_eq((first["value"] as Dictionary).keys(), ["layout"])
	var layout: Dictionary = first["value"]["layout"]
	assert_eq(int(layout["mine_count"]), 10)
	assert_false((layout["mine_indices"] as Array).has(9))
	layout.mine_indices.clear()
	assert_eq(replay.value.layout.mine_indices.size(), 10)


func test_layout_matches_full_generation_with_exclusions_extra_mines_and_errors() -> void:
	const GENERATOR := preload("res://scripts/domain/minesweeper/MinesweeperBoardGenerator.gd")
	var port := PORT.new()
	var spec := _board_spec("zero", ["first_cell_safe", "first_cell_zero"])
	spec.pressure = 159
	spec.raw_extra_mines = 53
	spec.requested_mine_count = 63
	for cell in [0, 1, 9, 63]:
		var full := GENERATOR.materialize_first_reveal(spec, cell)
		assert_true(full.ok)
		if not full.ok: return
		assert_eq(port.materialize(spec, cell), {
			"ok": true, "code": &"ok", "value": {"layout": full.value.layout}, "receipt": {}})
	assert_eq(port.materialize(spec, 64).code, &"cell_index_out_of_range")
	spec.base_mine_count = 60
	assert_eq(port.materialize(spec, 9).code, &"base_mine_count_infeasible")
	spec.explosion_stream_id = ""
	assert_eq(port.materialize(spec, 0).code, &"spec_field_invalid")


func test_debug_search_projects_real_generator_progress_and_certification_into_exact_port_shapes() -> void:
	var port := PORT.new()
	var spec := _board_spec("debug", ["first_cell_safe", "forced_no_guess"])
	var begun: Dictionary = port.begin_search(spec)
	assert_true(begun.get("ok", false), JSON.stringify(begun))
	assert_eq((begun["value"] as Dictionary).keys(), ["frontier"])
	var frontier: Dictionary = begun["value"]["frontier"]
	var forced_cell := int(frontier["forced_cell"])

	var completed := port.run_search_slice(frontier)
	for slice in range(200):
		if not completed.ok or completed.value.done: break
		completed = port.run_search_slice(completed.value.frontier)

	assert_true(completed.get("ok", false), JSON.stringify(completed))
	assert_eq((completed["value"] as Dictionary).keys(),
		["done", "layout", "forced_cell", "proof_sha256"])
	assert_true(bool(completed["value"]["done"]))
	assert_eq(int(completed["value"]["forced_cell"]), forced_cell)
	assert_null(completed["value"]["proof_sha256"])
	var layout: Dictionary = completed["value"]["layout"]
	assert_false((layout["mine_indices"] as Array).has(forced_cell))


func test_debug_search_keeps_a_searching_frontier_in_the_exact_progress_shape() -> void:
	var port := PORT.new()
	var spec := _board_spec("progress", ["first_cell_safe", "forced_no_guess"])
	spec.width = 22
	spec.height = 22
	spec.base_mine_count = 99
	spec.requested_mine_count = 99
	var begun := port.begin_search(spec)
	assert_true(begun.ok)
	if not begun.ok: return
	var frontier: Dictionary = begun.value.frontier
	var progressed := port.run_search_slice(frontier)
	assert_true(progressed.ok)
	if not progressed.ok: return
	assert_eq(progressed.value.keys(), ["done", "frontier"])
	assert_false(progressed.value.done)
	if progressed.value.done: return
	assert_eq(progressed.value.frontier.forced_cell, frontier.forced_cell)
	assert_eq(progressed.value.frontier.candidate_ordinal, 2)


func _board_spec(nonce_suffix: String, capability_ids: Array[String]) -> Dictionary:
	return {
		"schema_version": 1, "board_kind": "solo_challenge", "board_token": "token-" + nonce_suffix,
		"board_token_receipt_id": "receipt-token-" + nonce_suffix, "difficulty_id": "beginner",
		"width": 8, "height": 8, "base_mine_count": 10, "pressure": 0,
		"penalty_points_today": 0, "raw_extra_mines": 0, "requested_mine_count": 10,
		"capability_ids": capability_ids,
		"placement_stream_id": "minesweeper_placement_v1",
		"placement_nonce": "port-placement-" + nonce_suffix,
		"placement_nonce_receipt_id": "receipt-placement-" + nonce_suffix,
		"debug_stream_id": "minesweeper_debug_v1", "debug_nonce": "port-debug-" + nonce_suffix,
		"debug_nonce_receipt_id": "receipt-debug-" + nonce_suffix,
		"explosion_stream_id": "minesweeper_explosion_v1",
		"explosion_nonce": "port-explosion-" + nonce_suffix,
		"explosion_nonce_receipt_id": "receipt-explosion-" + nonce_suffix,
		"generator_version": "dwm_generator_v1", "verifier_version": "visible_deduction_v1",
	}
