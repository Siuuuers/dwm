class_name MinesweeperBoardSchema
extends RefCounted


const DEBUG_CLEAR_PREFIX := "debug-clear:"

const _SPEC_KEYS := [
	"schema_version", "board_kind", "board_token", "board_token_receipt_id", "difficulty_id",
	"width", "height", "base_mine_count", "pressure", "penalty_points_today", "raw_extra_mines",
	"requested_mine_count", "capability_ids", "placement_stream_id", "placement_nonce",
	"placement_nonce_receipt_id", "debug_stream_id", "debug_nonce", "debug_nonce_receipt_id",
	"explosion_stream_id", "explosion_nonce", "explosion_nonce_receipt_id", "generator_version",
	"verifier_version",
]
const _BLANK_CHECK_FIELDS := [
	"board_token", "board_token_receipt_id", "difficulty_id", "placement_nonce",
	"placement_nonce_receipt_id", "debug_nonce", "debug_nonce_receipt_id", "explosion_nonce",
	"explosion_nonce_receipt_id",
]
const GENERATOR_SPEC_KEYS := [
	"schema_version", "board_kind", "difficulty_id", "width", "height", "base_mine_count",
	"raw_extra_mines", "requested_mine_count", "capability_ids", "placement_stream_id",
	"placement_nonce", "debug_stream_id", "debug_nonce", "explosion_stream_id", "explosion_nonce",
	"generator_version", "verifier_version",
]
const _GENERATOR_BLANK_CHECK_FIELDS := [
	"difficulty_id", "placement_nonce", "debug_nonce", "explosion_nonce",
]
const _BOARD_KINDS := ["desktop", "solo_challenge", "pair_challenge"]
const _FROZEN_SPEC := {
	"placement_stream_id": "minesweeper_placement_v1",
	"debug_stream_id": "minesweeper_debug_v1",
	"explosion_stream_id": "minesweeper_explosion_v1",
	"generator_version": "dwm_generator_v1",
	"verifier_version": "visible_deduction_v1",
}

const _LAYOUT_KEYS := ["schema_version", "width", "height", "mine_indices", "mine_count"]
const _BOARD_KEYS := [
	"schema_version", "width", "height", "mine_indices", "mine_count", "revealed_indices",
	"flagged_indices", "adjacency_counts", "exploded_index", "terminal", "outcome", "revision",
	"actions",
]
const _ACTION_KEYS := ["transaction_id", "kind", "cell_index", "revision"]
const _ACTION_KINDS := [&"reveal", &"set_flag", &"chord"]


static var _adjacency := {8: null, 16: null, 18: null, 22: null}


static func check_spec(spec: Dictionary, generator_only: bool = false) -> Dictionary:
	var shape := check_keys(spec, GENERATOR_SPEC_KEYS if generator_only else _SPEC_KEYS, &"spec_member_set_invalid")
	if not shape.ok: return shape
	if not spec.schema_version is int or spec.schema_version != 1:
		return _fail(&"spec_field_invalid", "schema_version must be exactly 1", {"field": "schema_version"})
	var board_kind: Variant = spec.board_kind
	if not board_kind is String or not _BOARD_KINDS.has(board_kind):
		return _fail(&"spec_field_invalid", "board_kind must be one of the frozen kinds", {"field": "board_kind"})
	for field: String in (_GENERATOR_BLANK_CHECK_FIELDS if generator_only else _BLANK_CHECK_FIELDS):
		var value: Variant = spec[field]
		if not value is String:
			return _fail(&"spec_field_invalid", "%s must be a string" % field, {"field": field})
		if value.strip_edges().is_empty():
			return _fail(&"spec_field_invalid", "%s must be nonblank" % field, {"field": field})

	var width: Variant = spec.width
	if not width is int or width <= 0:
		return _fail(&"spec_field_invalid", "width must be a positive integer", {"field": "width"})
	var height: Variant = spec.height
	if not height is int or height <= 0:
		return _fail(&"spec_field_invalid", "height must be a positive integer", {"field": "height"})
	var base: Variant = spec.base_mine_count
	if not base is int or base < 0:
		return _fail(&"spec_field_invalid", "base_mine_count must be a nonnegative integer", {"field": "base_mine_count"})
	var raw_extra: Variant = spec.raw_extra_mines
	if generator_only:
		if not raw_extra is int or raw_extra < 0:
			return _fail(&"spec_field_invalid", "raw_extra_mines must be a nonnegative integer", {"field": "raw_extra_mines"})
	else:
		var pressure: Variant = spec.pressure
		if not pressure is int or pressure < 0:
			return _fail(&"spec_field_invalid", "pressure must be a nonnegative integer", {"field": "pressure"})
		var penalty: Variant = spec.penalty_points_today
		if not penalty is int or penalty < 0:
			return _fail(&"spec_field_invalid", "penalty_points_today must be a nonnegative integer",
				{"field": "penalty_points_today"})

		var expected_raw_extra: int = floori(float(pressure) / 3.0) + penalty
		if not raw_extra is int or raw_extra != expected_raw_extra:
			return _fail(&"spec_field_invalid",
				"raw_extra_mines must equal floor(pressure/3)+penalty_points_today",
				{"field": "raw_extra_mines", "expected": expected_raw_extra, "actual": raw_extra})

	var requested: Variant = spec.requested_mine_count
	if not requested is int:
		return _fail(&"spec_field_invalid", "requested_mine_count must be an integer", {"field": "requested_mine_count"})
	if requested < base or requested > base + raw_extra:
		return _fail(&"spec_field_invalid",
			"requested_mine_count must be between base_mine_count and base_mine_count+raw_extra_mines",
			{"field": "requested_mine_count"})
	if requested > width * height - 1:
		return _fail(&"spec_field_invalid", "requested_mine_count must leave at least one safe cell",
			{"field": "requested_mine_count"})

	var capability_ids: Variant = spec.capability_ids
	if not capability_ids is Array:
		return _fail(&"spec_field_invalid", "capability_ids must be an array", {"field": "capability_ids"})
	for entry: Variant in (capability_ids as Array):
		if not entry is String:
			return _fail(&"spec_field_invalid", "capability_ids must contain only strings", {"field": "capability_ids"})

	for field: String in _FROZEN_SPEC:
		var literal: Variant = spec[field]
		if not (literal is String or literal is StringName) or literal != _FROZEN_SPEC[field]:
			return _fail(&"spec_field_invalid", "%s is frozen" % field, {"field": field})

	return {"ok": true}


static func parse_mine_set(layout: Dictionary) -> Dictionary:
	if not layout.has_all(["width", "height", "mine_indices"]):
		return _fail(&"layout_field_invalid", "layout must include width, height, mine_indices", {})
	if not layout.width is int or layout.width <= 0:
		return _fail(&"layout_field_invalid", "width must be a positive integer", {"field": "width"})
	if not layout.height is int or layout.height <= 0:
		return _fail(&"layout_field_invalid", "height must be a positive integer", {"field": "height"})
	var width: int = layout.width
	var height: int = layout.height
	var total_cells: int = width * height
	if not layout.mine_indices is Array:
		return _fail(&"layout_field_invalid", "mine_indices must be an array", {"field": "mine_indices"})
	var mine_set: Dictionary = {}
	for index: Variant in layout.mine_indices:
		if not index is int:
			return _fail(&"layout_field_invalid", "mine_indices must contain only integers", {})
		if index < 0 or index >= total_cells:
			return _fail(&"layout_field_invalid", "mine_indices entry out of range", {"value": index})
		if mine_set.has(index):
			return _fail(&"layout_field_invalid", "mine_indices must not repeat", {"value": index})
		mine_set[index] = true
	return {"ok": true, "width": width, "height": height, "mine_set": mine_set}


static func validate_layout(layout: Dictionary, spec: Dictionary) -> Dictionary:
	var spec_check := check_spec(spec)
	if not spec_check.ok: return spec_check
	var shape := check_keys(layout, _LAYOUT_KEYS, &"layout_member_set_invalid")
	if not shape.ok: return shape
	if not layout.schema_version is int or layout.schema_version != 1:
		return _fail(&"layout_field_invalid", "schema_version must be exactly 1", {"field": "schema_version"})

	var size := check_layout_size(layout.width, layout.height, spec)
	if not size.ok: return size
	var indices := _index_set(layout.mine_indices, spec.width * spec.height)
	if not indices.ok:
		return _fail(&"layout_field_invalid", "mine_indices invalid: %s" % indices.message,
			{"field": "mine_indices"})
	var mine_indices: Array[int] = []
	mine_indices.assign(indices.value.keys())
	mine_indices.sort()
	var actual_mine_count: int = mine_indices.size()
	var count := check_layout_mine_count(actual_mine_count, spec)
	if not count.ok: return count

	var claimed_mine_count: Variant = layout.mine_count
	if not claimed_mine_count is int or claimed_mine_count != actual_mine_count:
		return _fail(&"layout_mine_count_mismatch", "mine_count does not match mine_indices",
			{"expected": actual_mine_count, "actual": claimed_mine_count})

	var canonical: Dictionary = {
		"schema_version": 1, "width": spec.width, "height": spec.height,
		"mine_indices": mine_indices, "mine_count": actual_mine_count,
	}
	return {"ok": true, "code": &"ok", "value": {"layout": canonical}, "receipt": {}}


static func check_layout_size(width: Variant, height: Variant, spec: Dictionary) -> Dictionary:
	if not width is int or width != spec.width:
		return _fail(&"layout_field_invalid", "width must match the spec", {"field": "width"})
	if not height is int or height != spec.height:
		return _fail(&"layout_field_invalid", "height must match the spec", {"field": "height"})
	return {"ok": true}


static func check_layout_mine_count(actual_mine_count: int, spec: Dictionary) -> Dictionary:
	if actual_mine_count < spec.base_mine_count or actual_mine_count > spec.requested_mine_count:
		return _fail(&"layout_mine_count_mismatch",
			"only requested extras may be reduced; the base mine count is retained",
			{"expected": spec.requested_mine_count, "actual": actual_mine_count})
	return {"ok": true}


static func check_board(board: Dictionary) -> Dictionary:
	var shape := check_keys(board, _BOARD_KEYS, &"board_member_set_invalid")
	if not shape.ok: return shape
	if not _is_int_like(board.schema_version) or int(board.schema_version) != 1:
		return _fail(&"board_field_invalid", "schema_version must be exactly 1", {"field": "schema_version"})

	var cells := parse_board_cells(board, true)
	if not cells.ok: return cells
	var width: int = cells.width
	var height: int = cells.height
	var total_cells := width * height
	var mine_set: Dictionary = cells.mine_set
	var revealed_set: Dictionary = cells.revealed_set
	var exploded_index: int = cells.exploded_index
	var adjacency_v: Variant = board.adjacency_counts
	if not adjacency_v is Array or (adjacency_v as Array).size() != total_cells:
		return _fail(&"board_field_invalid", "adjacency_counts must have width*height entries",
			{"field": "adjacency_counts"})
	var expected_adjacency := adjacency_counts(mine_set, width, height)
	var adjacency_array: Array = adjacency_v
	if adjacency_array != expected_adjacency:
		for index in range(total_cells):
			var count: Variant = adjacency_array[index]
			if (not count is int and not count is float) or count != expected_adjacency[index]:
				return _fail(&"board_adjacency_mismatch",
					"adjacency_counts does not match the hidden mine layout", {"cell_index": index})

	var expected_outcome := StringName(board_outcome(total_cells, mine_set, revealed_set, exploded_index))
	var expected_terminal := expected_outcome != &"active"
	if not board.terminal is bool or bool(board.terminal) != expected_terminal:
		return _fail(&"board_terminal_mismatch", "terminal does not match the recomputed truth", {})
	var outcome: Variant = board.outcome
	if not (outcome is String or outcome is StringName) or outcome != expected_outcome:
		return _fail(&"board_outcome_mismatch", "outcome does not match the recomputed truth",
			{"expected": expected_outcome, "actual": outcome})

	var actions_v: Variant = board.actions
	if not actions_v is Array:
		return _fail(&"board_field_invalid", "actions must be an array", {"field": "actions"})
	var actions: Array = actions_v
	var checked := check_actions(actions, total_cells)
	if not checked.ok: return checked
	if not _is_int_like(board.revision) or int(board.revision) != actions.size():
		return _fail(&"board_revision_mismatch", "revision must equal the number of applied actions", {})

	return {"ok": true}


static func check_actions(actions: Array, total_cells: int) -> Dictionary:
	var seen_transactions: Dictionary = {}
	for order in range(actions.size()):
		var action: Variant = actions[order]
		if not action is Dictionary:
			return _fail(&"board_action_invalid", "each action must be a dictionary", {"index": order})
		var entry: Dictionary = action
		if not entry.has_all(_ACTION_KEYS):
			return _fail(&"board_action_invalid", "action is missing required members", {"index": order})
		var transaction_id: Variant = entry["transaction_id"]
		if not transaction_id is String or transaction_id.strip_edges().is_empty():
			return _fail(&"board_action_invalid", "transaction_id must be nonblank", {"index": order})
		if seen_transactions.has(transaction_id):
			return _fail(&"board_action_invalid", "duplicate transaction_id in the action ledger",
				{"transaction_id": transaction_id})
		seen_transactions[transaction_id] = true
		if not _ACTION_KINDS.has(entry.kind):
			return _fail(&"board_action_invalid", "unknown action kind", {"index": order})
		var cell: Variant = entry.cell_index
		if (not cell is int and not _is_int_like(cell)) or cell < 0 or cell >= total_cells:
			return _fail(&"board_action_invalid", "action cell_index must be a valid cell index", {"index": order})
		var revision: Variant = entry.revision
		if (not revision is int and not revision is float) or revision != order + 1:
			return _fail(&"board_action_sequence_invalid",
				"action revisions must be sequential starting at 1", {"index": order})

	return {"ok": true}


static func parse_board_cells(board: Dictionary, check_count: bool) -> Dictionary:
	var width_v: Variant = board.width
	var height_v: Variant = board.height
	if not _is_int_like(width_v) or int(width_v) <= 0:
		return _fail(&"board_field_invalid", "width must be a positive integer", {"field": "width"})
	if not _is_int_like(height_v) or int(height_v) <= 0:
		return _fail(&"board_field_invalid", "height must be a positive integer", {"field": "height"})
	var width: int = int(width_v)
	var height: int = int(height_v)
	var total_cells: int = width * height

	var mine_check := _index_set(board.mine_indices, total_cells)
	if not mine_check.ok:
		return _fail(&"board_field_invalid", "mine_indices invalid: %s" % mine_check.message,
			{"field": "mine_indices"})
	var mine_set: Dictionary = mine_check.value
	if check_count and (not _is_int_like(board.mine_count) or int(board.mine_count) != mine_set.size()):
		return _fail(&"board_mine_count_mismatch", "mine_count does not match mine_indices", {})

	var revealed_check := _index_set(board.revealed_indices, total_cells)
	if not revealed_check.ok:
		return _fail(&"board_field_invalid", "revealed_indices invalid: %s" % revealed_check.message,
			{"field": "revealed_indices"})
	var revealed_set: Dictionary = revealed_check.value

	var flagged_check := _index_set(board.flagged_indices, total_cells)
	if not flagged_check.ok:
		return _fail(&"board_field_invalid", "flagged_indices invalid: %s" % flagged_check.message,
			{"field": "flagged_indices"})
	var overlap := total_cells
	for f: int in flagged_check.value:
		if revealed_set.has(f): overlap = mini(overlap, f)
	if overlap < total_cells:
		return _fail(&"board_revealed_flagged_overlap",
			"a cell cannot be both revealed and flagged", {"cell_index": overlap})

	var exploded_v: Variant = board.exploded_index
	if not _is_int_like(exploded_v) or int(exploded_v) < -1 or int(exploded_v) >= total_cells:
		return _fail(&"board_field_invalid", "exploded_index must be -1 or a valid cell index", {"field": "exploded_index"})
	var exploded_index: int = int(exploded_v)
	if exploded_index != -1 and not (revealed_set.has(exploded_index) and mine_set.has(exploded_index)):
		return _fail(&"board_field_invalid", "exploded_index must be a revealed mine cell", {"field": "exploded_index"})

	return {"ok": true, "width": width, "height": height, "mine_set": mine_set,
		"revealed_set": revealed_set, "flagged_set": flagged_check.value, "exploded_index": exploded_index}


static func _is_int_like(value: Variant) -> bool:
	return value is int or (value is float and value == floorf(value))


static func _index_set(value: Variant, total_cells: int) -> Dictionary:
	if not value is Array:
		return {"ok": false, "message": "must be an array"}
	var seen: Dictionary = {}
	for entry: Variant in (value as Array):
		if not entry is int and (not entry is float or entry != floorf(entry)):
			return {"ok": false, "message": "must contain only integers"}
		var index: int = entry
		if index < 0 or index >= total_cells:
			return {"ok": false, "message": "index out of range: %d" % index}
		if seen.has(index):
			return {"ok": false, "message": "duplicate index: %d" % index}
		seen[index] = true
	return {"ok": true, "value": seen}


static func board_outcome(total_cells: int, mine_set: Dictionary, revealed_set: Dictionary,
		exploded_index: int) -> String:
	if exploded_index != -1:
		return "exploded"
	var safe_cells := total_cells - mine_set.size()
	if revealed_set.size() < safe_cells:
		return "active"
	var revealed_safe := revealed_set.size()
	for mine: int in mine_set:
		if revealed_set.has(mine):
			revealed_safe -= 1
	return "cleared" if revealed_safe == safe_cells else "active"


static func adjacency_counts(mine_set: Dictionary, width: int, height: int) -> Array[int]:
	var counts: Array[int] = []
	counts.resize(width * height)
	var rows := neighbor_rows(width, height)
	for mine: int in mine_set:
		var cells: Array[int] = rows[mine] if not rows.is_empty() else _neighbor_indices(mine, width, height)
		for cell in cells:
			counts[cell] += 1
	for mine: int in mine_set:
		if mine >= 0 and mine < counts.size():
			counts[mine] = 0
	return counts


static func neighbor_rows(width: int, height: int) -> Array:
	if width != height or not _adjacency.has(width): return []
	var cached: Variant = _adjacency[width]
	if cached != null: return cached
	var rows := []
	rows.resize(width * width)
	for cell in rows.size():
		var row := _neighbor_indices(cell, width, width)
		row.make_read_only()
		rows[cell] = row
	rows.make_read_only()
	_adjacency[width] = rows
	return rows


static func neighbor_view(index: int, width: int, height: int) -> Array[int]:
	var rows := neighbor_rows(width, height)
	return _neighbor_indices(index, width, height) if rows.is_empty() else rows[index]


static func neighbors(index: int, width: int, height: int) -> Array[int]:
	var row := neighbor_view(index, width, height)
	return row.duplicate() if row.is_read_only() else row


static func _neighbor_indices(index: int, width: int, height: int) -> Array[int]:
	var x := index % width
	var y := index / width
	var result: Array[int] = []
	var left := maxi(0, x - 1)
	var right := mini(width, x + 2)
	for row in range(maxi(0, y - 1), mini(height, y + 2)):
		for column in range(left, right):
			var cell := row * width + column
			if cell != index: result.append(cell)
	return result


static func check_keys(value: Dictionary, expected: Array, code: StringName) -> Dictionary:
	if value.size() != expected.size():
		return _fail(code, "expected %d members, saw %d" % [expected.size(), value.size()], {"size": value.size()})
	if not value.has_all(expected):
		for key: String in expected:
			if not value.has(key):
				return _fail(code, "missing member: %s" % key, {"missing": key})
	return {"ok": true}


static func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}


static func validate_shell(shell: Dictionary, width: int, height: int, check_only: bool = false) -> Dictionary:
	if width <= 0 or height <= 0 or shell.size() != 2 or not shell.get("actions") is Array \
			or not shell.get("flagged_indices") is Array:
		return _fail(&"invalid_board_shell", "shell requires flags and actions", {})
	if check_only and shell.actions.is_empty() and shell.flagged_indices.is_empty(): return {"ok": true}
	var flags: Dictionary = {}
	var transactions: Dictionary = {}
	var actions: Array = []
	for raw: Variant in shell.actions:
		if not raw is Dictionary or raw.size() != 5 or str(raw.get("kind", "")) != "set_flag" \
				or not raw.get("transaction_id") is String or raw.transaction_id.strip_edges().is_empty() \
				or transactions.has(raw.transaction_id) or not _is_int_like(raw.get("cell_index")) \
				or not _is_int_like(raw.get("revision")) or int(raw.revision) != transactions.size() + 1 \
				or not raw.get("flagged") is bool:
			return _fail(&"invalid_board_shell", "invalid shell action", {})
		var index: int = int(raw.cell_index)
		if index < 0 or index >= width * height:
			return _fail(&"invalid_board_shell", "shell cell out of range", {})
		transactions[raw.transaction_id] = true
		if raw.flagged: flags[index] = true
		else: flags.erase(index)
		if not check_only:
			actions.append({"transaction_id": str(raw.transaction_id), "kind": "set_flag",
				"cell_index": index, "flagged": bool(raw.flagged), "revision": transactions.size()})
	var supplied := {}
	var previous := -1
	var matches: bool = shell.flagged_indices.size() == flags.size()
	for raw: Variant in shell.flagged_indices:
		if not _is_int_like(raw) or supplied.has(int(raw)):
			return _fail(&"invalid_board_shell", "invalid shell flags", {})
		var index := int(raw)
		matches = matches and index > previous and flags.has(index)
		supplied[index] = true
		previous = index
	if not matches:
		return _fail(&"invalid_board_shell", "shell flags disagree with history", {})
	if check_only: return {"ok": true}
	return {"ok": true, "value": {"shell": {"flagged_indices": supplied.keys(), "actions": actions}}}


static func clear_debug_flags(shell: Dictionary) -> void:
	if shell.flagged_indices.is_empty(): return
	var actions: Array = shell.actions
	for index: int in shell.flagged_indices:
		var revision := actions.size() + 1
		actions.append({"transaction_id": DEBUG_CLEAR_PREFIX + str(revision), "kind": "set_flag",
			"cell_index": index, "flagged": false, "revision": revision})
	shell["flagged_indices"] = []
