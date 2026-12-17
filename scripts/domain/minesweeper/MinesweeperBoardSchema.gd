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


static func check_spec(spec: Dictionary, generator_only: bool = false) -> Dictionary:
	var shape := check_keys(spec, GENERATOR_SPEC_KEYS if generator_only else _SPEC_KEYS, &"spec_member_set_invalid")
	if not shape.get("ok", false):
		return shape
	if not spec["schema_version"] is int or int(spec["schema_version"]) != 1:
		return _fail(&"spec_field_invalid", "schema_version must be exactly 1", {"field": "schema_version"})
	var board_kind: Variant = spec["board_kind"]
	if not board_kind is String or not _BOARD_KINDS.has(String(board_kind)):
		return _fail(&"spec_field_invalid", "board_kind must be one of the frozen kinds", {"field": "board_kind"})
	for field: String in (_GENERATOR_BLANK_CHECK_FIELDS if generator_only else _BLANK_CHECK_FIELDS):
		var nonblank := _nonblank_string(spec.get(field), field)
		if not nonblank.get("ok", false):
			return nonblank

	var width_v: Variant = spec["width"]
	if not width_v is int or int(width_v) <= 0:
		return _fail(&"spec_field_invalid", "width must be a positive integer", {"field": "width"})
	var height_v: Variant = spec["height"]
	if not height_v is int or int(height_v) <= 0:
		return _fail(&"spec_field_invalid", "height must be a positive integer", {"field": "height"})
	var base_mine_count_v: Variant = spec["base_mine_count"]
	if not base_mine_count_v is int or int(base_mine_count_v) < 0:
		return _fail(&"spec_field_invalid", "base_mine_count must be a nonnegative integer", {"field": "base_mine_count"})
	var raw_extra_v: Variant = spec["raw_extra_mines"]
	if generator_only:
		if not raw_extra_v is int or int(raw_extra_v) < 0:
			return _fail(&"spec_field_invalid", "raw_extra_mines must be a nonnegative integer", {"field": "raw_extra_mines"})
	else:
		var pressure_v: Variant = spec["pressure"]
		if not pressure_v is int or int(pressure_v) < 0:
			return _fail(&"spec_field_invalid", "pressure must be a nonnegative integer", {"field": "pressure"})
		var penalty_v: Variant = spec["penalty_points_today"]
		if not penalty_v is int or int(penalty_v) < 0:
			return _fail(&"spec_field_invalid", "penalty_points_today must be a nonnegative integer",
				{"field": "penalty_points_today"})

		var expected_raw_extra: int = floori(float(pressure_v) / 3.0) + int(penalty_v)
		if not raw_extra_v is int or int(raw_extra_v) != expected_raw_extra:
			return _fail(&"spec_field_invalid",
				"raw_extra_mines must equal floor(pressure/3)+penalty_points_today",
				{"field": "raw_extra_mines", "expected": expected_raw_extra, "actual": raw_extra_v})

	var requested_v: Variant = spec["requested_mine_count"]
	if not requested_v is int:
		return _fail(&"spec_field_invalid", "requested_mine_count must be an integer", {"field": "requested_mine_count"})
	var requested: int = int(requested_v)
	var base: int = int(base_mine_count_v)
	if requested < base or requested > base + int(raw_extra_v):
		return _fail(&"spec_field_invalid",
			"requested_mine_count must be between base_mine_count and base_mine_count+raw_extra_mines",
			{"field": "requested_mine_count"})
	if requested > int(width_v) * int(height_v) - 1:
		return _fail(&"spec_field_invalid", "requested_mine_count must leave at least one safe cell",
			{"field": "requested_mine_count"})

	var capability_ids: Variant = spec["capability_ids"]
	if not capability_ids is Array:
		return _fail(&"spec_field_invalid", "capability_ids must be an array", {"field": "capability_ids"})
	for entry: Variant in (capability_ids as Array):
		if not entry is String:
			return _fail(&"spec_field_invalid", "capability_ids must contain only strings", {"field": "capability_ids"})

	for field: String in _FROZEN_SPEC:
		if String(spec[field]) != _FROZEN_SPEC[field]:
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
	if not spec_check.get("ok", false):
		return spec_check
	var shape := check_keys(layout, _LAYOUT_KEYS, &"layout_member_set_invalid")
	if not shape.get("ok", false):
		return shape
	if not layout["schema_version"] is int or int(layout["schema_version"]) != 1:
		return _fail(&"layout_field_invalid", "schema_version must be exactly 1", {"field": "schema_version"})

	var width_v: Variant = layout["width"]
	var height_v: Variant = layout["height"]
	if not width_v is int or int(width_v) != int(spec["width"]):
		return _fail(&"layout_field_invalid", "width must match the spec", {"field": "width"})
	if not height_v is int or int(height_v) != int(spec["height"]):
		return _fail(&"layout_field_invalid", "height must match the spec", {"field": "height"})
	var width: int = int(width_v)
	var height: int = int(height_v)
	var total_cells: int = width * height

	var indices := _index_set(layout.get("mine_indices"), total_cells)
	if not indices.get("ok", false):
		return _fail(&"layout_field_invalid", "mine_indices invalid: %s" % indices.get("message", ""),
			{"field": "mine_indices"})
	var mine_indices: Array[int] = []
	mine_indices.assign(indices.value.keys())
	mine_indices.sort()
	var actual_mine_count: int = mine_indices.size()
	if actual_mine_count < int(spec["base_mine_count"]) or actual_mine_count > int(spec["requested_mine_count"]):
		return _fail(&"layout_mine_count_mismatch",
			"only requested extras may be reduced; the base mine count is retained",
			{"expected": spec["requested_mine_count"], "actual": actual_mine_count})

	var claimed_mine_count: Variant = layout["mine_count"]
	if not claimed_mine_count is int or int(claimed_mine_count) != actual_mine_count:
		return _fail(&"layout_mine_count_mismatch", "mine_count does not match mine_indices",
			{"expected": actual_mine_count, "actual": claimed_mine_count})

	var canonical: Dictionary = {
		"schema_version": 1, "width": width, "height": height,
		"mine_indices": mine_indices, "mine_count": actual_mine_count,
	}
	return {"ok": true, "code": &"ok", "value": {"layout": canonical}, "receipt": {}}


static func check_board(board: Dictionary) -> Dictionary:
	var shape := check_keys(board, _BOARD_KEYS, &"board_member_set_invalid")
	if not shape.get("ok", false):
		return shape
	if not _is_int_like(board["schema_version"]) or int(board["schema_version"]) != 1:
		return _fail(&"board_field_invalid", "schema_version must be exactly 1", {"field": "schema_version"})

	var width_v: Variant = board["width"]
	var height_v: Variant = board["height"]
	if not _is_int_like(width_v) or int(width_v) <= 0:
		return _fail(&"board_field_invalid", "width must be a positive integer", {"field": "width"})
	if not _is_int_like(height_v) or int(height_v) <= 0:
		return _fail(&"board_field_invalid", "height must be a positive integer", {"field": "height"})
	var width: int = int(width_v)
	var height: int = int(height_v)
	var total_cells: int = width * height

	var mine_check := _index_set(board.get("mine_indices"), total_cells)
	if not mine_check.get("ok", false):
		return _fail(&"board_field_invalid", "mine_indices invalid: %s" % mine_check.get("message", ""),
			{"field": "mine_indices"})
	var mine_set: Dictionary = mine_check.value
	if not _is_int_like(board["mine_count"]) or int(board["mine_count"]) != mine_set.size():
		return _fail(&"board_mine_count_mismatch", "mine_count does not match mine_indices", {})

	var revealed_check := _index_set(board.get("revealed_indices"), total_cells)
	if not revealed_check.get("ok", false):
		return _fail(&"board_field_invalid", "revealed_indices invalid: %s" % revealed_check.get("message", ""),
			{"field": "revealed_indices"})
	var revealed_set: Dictionary = revealed_check.value

	var flagged_check := _index_set(board.get("flagged_indices"), total_cells)
	if not flagged_check.get("ok", false):
		return _fail(&"board_field_invalid", "flagged_indices invalid: %s" % flagged_check.get("message", ""),
			{"field": "flagged_indices"})
	var overlap := total_cells
	for f: int in flagged_check.value:
		if revealed_set.has(f): overlap = mini(overlap, f)
	if overlap < total_cells:
		return _fail(&"board_revealed_flagged_overlap",
			"a cell cannot be both revealed and flagged", {"cell_index": overlap})

	var adjacency_v: Variant = board["adjacency_counts"]
	if not adjacency_v is Array or (adjacency_v as Array).size() != total_cells:
		return _fail(&"board_field_invalid", "adjacency_counts must have width*height entries",
			{"field": "adjacency_counts"})
	var expected_adjacency := adjacency_counts(mine_set, width, height)
	var adjacency_array: Array = adjacency_v
	if adjacency_array.get_typed_builtin() != TYPE_INT or adjacency_array != expected_adjacency:
		for index in range(total_cells):
			var count: Variant = adjacency_array[index]
			if (not count is int and not count is float) or count != expected_adjacency[index]:
				return _fail(&"board_adjacency_mismatch",
					"adjacency_counts does not match the hidden mine layout", {"cell_index": index})

	var exploded_v: Variant = board["exploded_index"]
	if not _is_int_like(exploded_v) or int(exploded_v) < -1 or int(exploded_v) >= total_cells:
		return _fail(&"board_field_invalid", "exploded_index must be -1 or a valid cell index", {"field": "exploded_index"})
	var exploded_index: int = int(exploded_v)
	if exploded_index != -1 and not (revealed_set.has(exploded_index) and mine_set.has(exploded_index)):
		return _fail(&"board_field_invalid", "exploded_index must be a revealed mine cell", {"field": "exploded_index"})

	var expected_outcome := StringName(board_outcome(total_cells, mine_set, revealed_set, exploded_index))
	var expected_terminal := expected_outcome != &"active"
	if not board["terminal"] is bool or bool(board["terminal"]) != expected_terminal:
		return _fail(&"board_terminal_mismatch", "terminal does not match the recomputed truth", {})
	if StringName(board["outcome"]) != expected_outcome:
		return _fail(&"board_outcome_mismatch", "outcome does not match the recomputed truth",
			{"expected": expected_outcome, "actual": board["outcome"]})

	var actions_v: Variant = board["actions"]
	if not actions_v is Array:
		return _fail(&"board_field_invalid", "actions must be an array", {"field": "actions"})
	var actions: Array = actions_v
	var seen_transactions: Dictionary = {}
	for order in range(actions.size()):
		var action: Variant = actions[order]
		if not action is Dictionary:
			return _fail(&"board_action_invalid", "each action must be a dictionary", {"index": order})
		var entry: Dictionary = action
		if not entry.has_all(_ACTION_KEYS):
			return _fail(&"board_action_invalid", "action is missing required members", {"index": order})
		var transaction_id: Variant = entry["transaction_id"]
		if not transaction_id is String or String(transaction_id).strip_edges().is_empty():
			return _fail(&"board_action_invalid", "transaction_id must be nonblank", {"index": order})
		if seen_transactions.has(transaction_id):
			return _fail(&"board_action_invalid", "duplicate transaction_id in the action ledger",
				{"transaction_id": transaction_id})
		seen_transactions[transaction_id] = true
		if not _ACTION_KINDS.has(entry.kind):
			return _fail(&"board_action_invalid", "unknown action kind", {"index": order})
		var cell: Variant = entry.cell_index
		if not _is_int_like(cell) or int(cell) < 0 or int(cell) >= total_cells:
			return _fail(&"board_action_invalid", "action cell_index must be a valid cell index", {"index": order})
		var revision: Variant = entry.revision
		if (not revision is int and not revision is float) or revision != order + 1:
			return _fail(&"board_action_sequence_invalid",
				"action revisions must be sequential starting at 1", {"index": order})

	if not _is_int_like(board["revision"]) or int(board["revision"]) != actions.size():
		return _fail(&"board_revision_mismatch", "revision must equal the number of applied actions", {})

	return {"ok": true}



static func _is_int_like(value: Variant) -> bool:
	return value is int or (value is float and value == floorf(value))


static func _index_set(value: Variant, total_cells: int) -> Dictionary:
	if not value is Array:
		return {"ok": false, "message": "must be an array"}
	var seen: Dictionary = {}
	for entry: Variant in (value as Array):
		if not entry is int and not _is_int_like(entry):
			return {"ok": false, "message": "must contain only integers"}
		var index: int = int(entry)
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
	for mine: int in mine_set:
		var x := mine % width
		var y := mine / width
		if x > 0 and x + 1 < width and y > 0 and y + 1 < height:
			var above := mine - width
			var below := mine + width
			counts[above - 1] += 1
			counts[above] += 1
			counts[above + 1] += 1
			counts[mine - 1] += 1
			counts[mine + 1] += 1
			counts[below - 1] += 1
			counts[below] += 1
			counts[below + 1] += 1
			continue
		var first_x := maxi(0, x - 1)
		var end_x := mini(width, x + 2)
		for row in range(maxi(0, y - 1), mini(height, y + 2)):
			var offset := row * width
			for cell in range(offset + first_x, offset + end_x):
				counts[cell] += 1
	for mine: int in mine_set:
		if mine >= 0 and mine < counts.size():
			counts[mine] = 0
	return counts


static func neighbors(index: int, width: int, height: int) -> Array[int]:
	var x := index % width
	var y := index / width
	var above := index - width
	var below := index + width
	if y > 0 and y + 1 < height:
		if x > 0 and x + 1 < width:
			return [above - 1, above, above + 1, index - 1, index + 1, below - 1, below, below + 1]
		if width == 1: return [above, below]
		if x == 0: return [above, above + 1, index + 1, below, below + 1]
		return [above - 1, above, index - 1, below - 1, below]
	if x > 0 and x + 1 < width:
		if height == 1: return [index - 1, index + 1]
		if y == 0: return [index - 1, index + 1, below - 1, below, below + 1]
		return [above - 1, above, above + 1, index - 1, index + 1]
	if width == 1:
		if height == 1: return []
		return [below if y == 0 else above]
	if height == 1:
		return [index + 1 if x == 0 else index - 1]
	if y == 0:
		if x == 0: return [index + 1, below, below + 1]
		return [index - 1, below - 1, below]
	if x == 0: return [above, above + 1, index + 1]
	return [above - 1, above, index - 1]


static func check_keys(value: Dictionary, expected: Array, code: StringName) -> Dictionary:
	if value.size() != expected.size():
		return _fail(code, "expected %d members, saw %d" % [expected.size(), value.size()], {"size": value.size()})
	if not value.has_all(expected):
		for key: String in expected:
			if not value.has(key):
				return _fail(code, "missing member: %s" % key, {"missing": key})
	return {"ok": true}


static func _nonblank_string(value: Variant, field: String) -> Dictionary:
	if not value is String:
		return _fail(&"spec_field_invalid", "%s must be a string" % field, {"field": field})
	if String(value).strip_edges().is_empty():
		return _fail(&"spec_field_invalid", "%s must be nonblank" % field, {"field": field})
	return {"ok": true}


static func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}


static func validate_shell(shell: Dictionary, width: int, height: int, check_only: bool = false) -> Dictionary:
	if width <= 0 or height <= 0 or shell.size() != 2 or not shell.get("actions") is Array \
			or not shell.get("flagged_indices") is Array:
		return _fail(&"invalid_board_shell", "shell requires flags and actions", {})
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
