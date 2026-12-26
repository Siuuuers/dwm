class_name MinesweeperBoardReducer
extends RefCounted


const _BOARD_FIELDS := ["width", "height", "mine_indices", "revealed_indices", "flagged_indices",
	"exploded_index", "terminal", "actions"]
const _READ_ONLY := preload("res://scripts/domain/ReadOnlyData.gd")
const _SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")


static var _last_layout: Dictionary = {}


static func _clues(parsed: Dictionary) -> Array[int]:
	var last := _last_layout
	if not last.is_empty() and last.width == parsed.width and last.height == parsed.height \
			and last.mines == parsed.mine_set:
		return last.counts
	var counts := _SCHEMA.adjacency_counts(parsed.mine_set, parsed.width, parsed.height)
	counts.make_read_only()
	parsed.mine_set.make_read_only()
	_last_layout = {"width": parsed.width, "height": parsed.height, "mines": parsed.mine_set, "counts": counts}
	return counts


static func first_reveal(layout: Dictionary, cell_index: int, shell: Dictionary = {}) -> Dictionary:
	var parsed := _SCHEMA.parse_mine_set(layout)
	if not parsed.get("ok", false):
		return parsed
	var width: int = parsed["width"]
	var height: int = parsed["height"]
	var mine_set: Dictionary = parsed["mine_set"]
	var total_cells: int = width * height

	if cell_index < 0 or cell_index >= total_cells:
		return _fail(&"cell_index_out_of_range", "cell_index is out of range", {"cell_index": cell_index})
	if mine_set.has(cell_index):
		return _fail(&"forced_cell_is_mine", "the forced first-reveal cell must never be a mine",
			{"cell_index": cell_index})

	var checked_shell: Dictionary = validate_shell(shell if not shell.is_empty() else {"flagged_indices": [], "actions": []}, width, height)
	if not checked_shell.ok: return checked_shell
	var retained_shell: Dictionary = checked_shell.value.shell
	if retained_shell.flagged_indices.has(cell_index):
		return _fail(&"cell_is_flagged", "Unflag before the first Reveal", {})
	var flagged_set: Dictionary = {}
	for index: int in retained_shell.flagged_indices: flagged_set[index] = true
	var adjacency := _clues(parsed)
	var revealed_set := {}
	_flood_reveal([cell_index], revealed_set, adjacency, width, height, flagged_set)

	_READ_ONLY.freeze(retained_shell.actions)
	var board := _build_board(parsed, revealed_set, flagged_set, adjacency, -1, retained_shell.actions)
	return {"ok": true, "code": &"ok", "value": {"board": board}, "receipt": {}}


static func reveal(board: Dictionary, cell_index: int, transaction_id: String) -> Dictionary:
	return apply_move(board, &"reveal", cell_index, transaction_id)


static func set_flag(board: Dictionary, cell_index: int, flagged: bool,
		transaction_id: String) -> Dictionary:
	return apply_move(board, &"set_flag", cell_index, transaction_id, flagged)


static func chord(board: Dictionary, cell_index: int, transaction_id: String) -> Dictionary:
	return apply_move(board, &"chord", cell_index, transaction_id)


static func apply_move(board: Dictionary, kind: StringName, cell_index: int,
		transaction_id: String, flagged: bool = false) -> Dictionary:
	if not board.has_all(_BOARD_FIELDS):
		for key: String in _BOARD_FIELDS:
			if not board.has(key):
				return _fail(&"board_field_invalid", "board is missing member: %s" % key, {"missing": key})
	var parsed := _SCHEMA.parse_board_cells(board, false)
	if not parsed.ok: return parsed
	if not board.actions is Array:
		return _fail(&"board_field_invalid", "actions must be an array", {})
	if transaction_id.strip_edges().is_empty():
		return _fail(&"invalid_transaction_id", "transaction_id must be nonblank", {})
	var total_cells: int = parsed.width * parsed.height
	var mines: Dictionary = parsed.mine_set
	var revealed: Dictionary = parsed.revealed_set
	var flags: Dictionary = parsed.flagged_set
	if _SCHEMA.board_outcome(total_cells, mines, revealed, parsed.exploded_index) != "active":
		return _fail(&"board_terminal", "no action may be applied to a terminal board", {})
	var history: Array = board.actions
	var loaded := not history.is_read_only() or board.width is float
	if loaded and not history.is_empty():
		var checked := _SCHEMA.check_actions(history, total_cells)
		if not checked.ok: return checked
	for entry: Dictionary in history:
		if entry.transaction_id != transaction_id: continue
		if entry.kind == kind and entry.cell_index == cell_index \
				and (kind != &"set_flag" or entry.get("flagged") == flagged):
			if loaded:
				board = _build_board(parsed, revealed, flags, _clues(parsed), -1, _copy_history(history))
			else:
				_READ_ONLY.freeze(board)
			return {"ok": true, "code": &"ok", "value": {"board": board}, "receipt": {}}
		return _fail(&"transaction_id_reused",
			"transaction_id was already used for a different action", {"transaction_id": transaction_id})
	if cell_index < 0 or cell_index >= total_cells:
		return _fail(&"cell_index_out_of_range", "cell_index is out of range", {"cell_index": cell_index})

	var action := {"transaction_id": transaction_id, "kind": String(kind), "cell_index": cell_index}
	var targets: Array[int] = []
	match kind:
		&"set_flag":
			if revealed.has(cell_index):
				return _fail(&"cell_already_revealed", "a revealed cell cannot be flagged", {"cell_index": cell_index})
			if flagged: flags[cell_index] = true
			else: flags.erase(cell_index)
			action["flagged"] = flagged
		&"reveal":
			if flags.has(cell_index):
				return _fail(&"cell_is_flagged", "a flagged cell must be unflagged before it can be revealed",
					{"cell_index": cell_index})
			if revealed.has(cell_index):
				return _fail(&"cell_already_revealed", "cell is already revealed", {"cell_index": cell_index})
			targets.append(cell_index)
		&"chord":
			var error := _chord_targets(parsed, cell_index, targets)
			if not error.is_empty(): return error
		_:
			return _fail(&"invalid_board_command_kind", "", {})

	action["revision"] = history.size() + 1
	var adjacency := _clues(parsed)
	var exploded := -1
	for target in targets:
		if mines.has(target) and (exploded == -1 or target < exploded): exploded = target
	if exploded != -1:
		for target in targets: revealed[target] = true
	elif not targets.is_empty():
		_flood_reveal(targets, revealed, adjacency, parsed.width, parsed.height, flags)
	var actions := _copy_history(history) if loaded else history.duplicate()
	action.make_read_only()
	actions.append(action)
	actions.make_read_only()
	var result := _build_board(parsed, revealed, flags, adjacency, exploded, actions)
	return {"ok": true, "code": &"ok", "value": {"board": result}, "receipt": {}}


static func _chord_targets(parsed: Dictionary, cell_index: int, targets: Array[int]) -> Dictionary:
	var revealed_set: Dictionary = parsed.revealed_set
	var mine_set: Dictionary = parsed.mine_set
	var flagged_set: Dictionary = parsed.flagged_set
	if not revealed_set.has(cell_index):
		return _fail(&"cell_not_revealed", "chord requires an already-revealed cell", {"cell_index": cell_index})
	var count := 0
	var neighbors := _SCHEMA.neighbor_view(cell_index, parsed.width, parsed.height)
	var flagged_neighbor_count := 0
	for neighbor: int in neighbors:
		if mine_set.has(neighbor): count += 1
		if flagged_set.has(neighbor):
			flagged_neighbor_count += 1
		elif not revealed_set.has(neighbor):
			targets.append(neighbor)
	if count == 0 or mine_set.has(cell_index):
		return _fail(&"chord_not_applicable", "chord requires a revealed cell with a nonzero count",
			{"cell_index": cell_index})

	if flagged_neighbor_count != count:
		return _fail(&"chord_flag_count_mismatch",
			"flagged neighbor count must exactly match the revealed cell's number",
			{"cell_index": cell_index, "expected": count, "actual": flagged_neighbor_count})

	return {}


static func _copy_history(history: Array) -> Array:
	var actions := []
	for prior: Dictionary in history:
		var owned := {"transaction_id": prior.transaction_id, "kind": str(prior.kind),
			"cell_index": int(prior.cell_index)}
		if owned.kind == "set_flag" and prior.get("flagged") is bool: owned["flagged"] = prior.flagged
		owned["revision"] = int(prior.revision)
		owned.make_read_only()
		actions.append(owned)
	return actions


static func _sorted_indices(indices: Dictionary) -> Array[int]:
	var ordered: Array[int] = []
	ordered.assign(indices.keys())
	ordered.sort()
	return ordered


static func _build_board(layout: Dictionary, revealed_set: Dictionary,
		flagged_set: Dictionary, adjacency: Array[int], exploded_index: int, actions: Array) -> Dictionary:
	var total_cells: int = layout.width * layout.height
	var mine_set: Dictionary = layout.mine_set
	var outcome := _SCHEMA.board_outcome(total_cells, mine_set, revealed_set, exploded_index)
	var board := {
		"schema_version": 1, "width": layout.width, "height": layout.height,
		"mine_indices": _sorted_indices(mine_set), "mine_count": mine_set.size(),
		"revealed_indices": _sorted_indices(revealed_set), "flagged_indices": _sorted_indices(flagged_set),
		"adjacency_counts": adjacency, "exploded_index": exploded_index,
		"terminal": outcome != "active", "outcome": outcome, "revision": actions.size(),
		"actions": actions,
	}
	_READ_ONLY.freeze(board)
	return board


static func _flood_reveal(pending_safe_cells: Array[int], revealed: Dictionary, adjacency: Array[int],
		width: int, height: int, blocked: Dictionary) -> void:
	for cell: int in pending_safe_cells:
		revealed[cell] = true
	var rows := _SCHEMA.neighbor_rows(width, height)
	while not pending_safe_cells.is_empty():
		var cell: int = pending_safe_cells.pop_back()
		if adjacency[cell] != 0:
			continue
		var nearby: Array[int] = rows[cell] if not rows.is_empty() else _SCHEMA.neighbors(cell, width, height)
		for neighbor in nearby:
			if revealed.has(neighbor) or blocked.has(neighbor):
				continue
			revealed[neighbor] = true
			if adjacency[neighbor] == 0:
				pending_safe_cells.append(neighbor)


static func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}


static func validate_shell(shell: Dictionary, width: int, height: int) -> Dictionary:
	return _SCHEMA.validate_shell(shell, width, height)

static func set_shell_flag(shell: Dictionary, width: int, height: int, cell_index: int,
		flagged: bool, transaction_id: String) -> Dictionary:
	var checked: Dictionary = validate_shell(shell, width, height)
	if not checked.ok: return checked
	if cell_index < 0 or cell_index >= width * height or transaction_id.strip_edges().is_empty():
		return _fail(&"invalid_shell_command", "invalid shell command", {})
	var candidate: Dictionary = checked.value.shell
	for action: Dictionary in candidate.actions:
		if action.transaction_id == transaction_id:
			if action.cell_index == cell_index and action.flagged == flagged:
				return {"ok": true, "value": {"shell": candidate}}
			return _fail(&"transaction_conflict", "shell command changed", {})
	var flags: Array = candidate.flagged_indices
	if flagged and not flags.has(cell_index): flags.append(cell_index)
	elif not flagged: flags.erase(cell_index)
	flags.sort()
	candidate.actions.append({"transaction_id": transaction_id, "kind": "set_flag", "cell_index": cell_index,
		"flagged": flagged, "revision": candidate.actions.size() + 1})
	return {"ok": true, "value": {"shell": candidate}}
