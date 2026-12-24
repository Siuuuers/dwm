class_name MinesweeperBoardGenerator
extends RefCounted


const _KERNEL := preload("res://scripts/domain/minesweeper/MinesweeperGeneratorKernel.gd")
const _PREPARATION := preload("res://scripts/domain/minesweeper/MinesweeperPreparationState.gd")
const _BOARD_SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")
const _REDUCER := preload("res://scripts/domain/minesweeper/MinesweeperBoardReducer.gd")
const _RNG := preload("res://scripts/domain/minesweeper/DeterministicRng32.gd")
const SLICE_OPERATION_BUDGET := 1024


static func materialize_layout(spec: Dictionary, first_cell: int) -> Dictionary:
	return _place_mines(spec, first_cell, _RNG.new())


static func _place_mines(spec: Dictionary, first_cell: int, placement_rng: _RNG) -> Dictionary:
	var spec_check: Dictionary = _BOARD_SCHEMA.check_spec(spec)
	if not spec_check.get("ok", false):
		return spec_check

	var width: int = int(spec["width"])
	var height: int = int(spec["height"])
	var total_cells: int = width * height
	if typeof(first_cell) != TYPE_INT or first_cell < 0 or first_cell >= total_cells:
		return _fail(&"cell_index_out_of_range", "first_cell is out of range", {"first_cell": first_cell})

	var capability_ids: Array = spec["capability_ids"]
	var zero_mode: bool = capability_ids.has("first_cell_zero")
	var pool := _KERNEL.placement_pool(first_cell, zero_mode, width, height)
	var base_mine_count: int = int(spec["base_mine_count"])
	if base_mine_count > pool.size():
		return _fail(&"base_mine_count_infeasible",
			"base_mine_count does not fit outside the first cell and its exclusions",
			{"base_mine_count": base_mine_count, "available_cells": pool.size()})
	var mine_count := mini(spec.requested_mine_count, pool.size())

	var placement_seeded := placement_rng.seed(StringName(spec["placement_stream_id"]), String(spec["placement_nonce"]))
	if not placement_seeded.get("ok", false):
		return placement_seeded
	var mine_indices: Array[int] = _KERNEL.sample_mine_indices(pool, mine_count, placement_rng)
	mine_indices.sort()

	var layout := {"schema_version": 1, "width": width, "height": height,
		"mine_indices": mine_indices, "mine_count": mine_indices.size()}

	return {"ok": true, "code": &"ok", "value": {"layout": layout}, "receipt": {}}


static func materialize_first_reveal(spec: Dictionary, first_cell: int) -> Dictionary:
	var placement_rng := _RNG.new()
	var placed := _place_mines(spec, first_cell, placement_rng)
	if not placed.ok: return placed
	var layout: Dictionary = placed.value.layout
	var explosion_seeded := _seed(StringName(spec["explosion_stream_id"]), String(spec["explosion_nonce"]))
	if not explosion_seeded.get("ok", false):
		return explosion_seeded
	var explosion_rng: RefCounted = explosion_seeded["value"]
	var dispositions := _KERNEL.sample_dispositions(layout.mine_count, explosion_rng)

	var revealed: Dictionary = _REDUCER.first_reveal(layout, first_cell)
	if not revealed.get("ok", false):
		return revealed

	return {"ok": true, "code": &"ok", "value": {
		"layout": layout, "board": (revealed["value"] as Dictionary)["board"],
		"mine_dispositions": dispositions,
		"placement_rng_state": placement_rng.capture()["value"],
		"explosion_rng_state": explosion_rng.capture()["value"],
	}, "receipt": {}}


static func begin_debug(spec: Dictionary) -> Dictionary:
	return _begin_debug(spec, null)


static func begin_debug_at_cell(spec: Dictionary, first_cell: int) -> Dictionary:
	return _begin_debug(spec, first_cell)


static func _begin_debug(spec: Dictionary, first_cell: Variant) -> Dictionary:
	var spec_check: Dictionary = _BOARD_SCHEMA.check_spec(spec)
	if not spec_check.get("ok", false):
		return spec_check
	var total_cells: int = int(spec["width"]) * int(spec["height"])

	if first_cell != null and (first_cell < 0 or first_cell >= total_cells):
		return _fail(&"cell_index_out_of_range", "first_cell is out of range", {"first_cell": first_cell})

	var debug_seeded := _seed(StringName(spec["debug_stream_id"]), String(spec["debug_nonce"]))
	if not debug_seeded.get("ok", false):
		return debug_seeded
	var debug_rng: RefCounted = debug_seeded["value"]
	var drawn: Dictionary = debug_rng.sample_bounded(total_cells)
	if not drawn.get("ok", false):
		return drawn
	var forced_cell: int = drawn.value.result if first_cell == null else first_cell
	var debug_state: Dictionary = debug_rng.capture()["value"]

	var placement_seeded := _seed(StringName(spec["placement_stream_id"]), String(spec["placement_nonce"]))
	if not placement_seeded.get("ok", false):
		return placement_seeded
	var placement_state: Dictionary = (placement_seeded["value"] as RefCounted).capture()["value"]

	var explosion_seeded := _seed(StringName(spec["explosion_stream_id"]), String(spec["explosion_nonce"]))
	if not explosion_seeded.get("ok", false):
		return explosion_seeded
	var explosion_state: Dictionary = (explosion_seeded["value"] as RefCounted).capture()["value"]

	var kernel_spec := _project_kernel_spec(spec)
	return _PREPARATION.make(kernel_spec, forced_cell, _KERNEL.MODE_CANDIDATE_SEARCH,
		placement_state, debug_state, explosion_state)


static func run_debug_slice(current: Dictionary) -> Dictionary:
	var preparation_check := _PREPARATION.check(current)
	if not preparation_check.ok:
		return preparation_check
	if StringName(current.status) != _KERNEL.STATUS_SEARCHING:
		return _fail(&"preparation_not_searching", "run_debug_slice requires a searching preparation", {})

	var cells: int = current.spec.width * current.spec.height
	var advanced := _KERNEL.advance(current, maxi(SLICE_OPERATION_BUDGET, cells))
	if not advanced.ok:
		return advanced
	var checked := _PREPARATION.check_advance(current, advanced)
	return advanced if checked.ok else checked


static func _project_kernel_spec(board_spec: Dictionary) -> Dictionary:
	var projected: Dictionary = {}
	for key: String in _KERNEL.SPEC_KEYS:
		projected[key] = board_spec[key]
	return projected


static func _seed(stream_id: StringName, nonce: String) -> Dictionary:
	var rng: RefCounted = _RNG.new()
	var seeded: Dictionary = rng.seed(stream_id, nonce)
	if not seeded.get("ok", false):
		return seeded
	return {"ok": true, "value": rng}


static func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}
