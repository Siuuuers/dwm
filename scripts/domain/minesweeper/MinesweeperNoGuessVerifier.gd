class_name MinesweeperNoGuessVerifier
extends RefCounted


const _SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")

const _RULE_ADJACENT_ZERO := &"adjacent_zero"
const _RULE_ADJACENT_FULL := &"adjacent_full"
const _RULE_SUBSET_DIFFERENCE := &"subset_difference"
const _RULE_GLOBAL_REMAINING := &"global_remaining"


static func verify(layout: Dictionary, forced_cell: int, operation_budget: int) -> Dictionary:
	if typeof(operation_budget) != TYPE_INT or operation_budget < 0:
		return _fail(&"invalid_operation_budget", "operation_budget must be a nonnegative integer", {})
	var parsed := _parse_layout(layout)
	if not parsed.get("ok", false):
		return parsed
	var width: int = parsed["width"]
	var height: int = parsed["height"]
	var mine_set: Dictionary = parsed["mine_set"]
	var total_cells: int = width * height
	var total_mines: int = mine_set.size()

	if forced_cell < 0 or forced_cell >= total_cells:
		return _fail(&"cell_index_out_of_range", "forced_cell is out of range", {"forced_cell": forced_cell})
	if mine_set.has(forced_cell):
		return _fail(&"forced_cell_is_mine", "the forced cell must never be a mine", {"forced_cell": forced_cell})

	var trace: Array = []
	var clues := _VisibleClues.new()

	clues.reveal(forced_cell, _SCHEMA.neighbors(forced_cell, width, height), mine_set)

	while true:
		if clues.revealed.size() == total_cells - total_mines:
			return _certified_result(trace)

		var deduction := clues.next_deduction(total_mines, total_cells)

		if deduction.is_empty():
			return _fail(&"guess_required",
				"no allowed rule can make further progress; the layout requires guessing beyond this point", {})

		if trace.size() + 1 > operation_budget:
			return _fail(&"generation_budget_exhausted",
				"the verifier exhausted its operation budget before certifying the layout", {})

		trace.append(deduction)
		for cell: Variant in (deduction["proven_safe"] as Array):
			var idx: int = int(cell)
			if mine_set.has(idx):
				return _fail(&"internal_deduction_unsound",
					"a cell proven safe by an allowed rule was actually a mine", {"cell_index": idx})
			clues.reveal(idx, _SCHEMA.neighbors(idx, width, height), mine_set)
		for cell: Variant in (deduction["proven_mine"] as Array):
			var idx: int = int(cell)
			if not mine_set.has(idx):
				return _fail(&"internal_deduction_unsound",
					"a cell proven mine by an allowed rule was actually safe", {"cell_index": idx})
			clues.mark_mine(idx, _SCHEMA.neighbors(idx, width, height))
	return _fail(&"unreachable", "the verification fixpoint loop must always return from within the loop", {})


static func _certified_result(trace: Array) -> Dictionary:
	# Only verifier-built steps enter this trace. Their keys and IDs are ASCII,
	# and their cell arrays contain integers, so sorted JSON is canonical.
	var trace_text := JSON.stringify(trace, "", true)
	return {"ok": true, "code": &"ok", "value": {
		"certified": true, "operation_count": trace.size(),
		"proof_trace": trace,
		"proof_trace_sha256": trace_text.sha256_text(),
	}, "receipt": {}}


class _VisibleClues:
	var revealed := {}
	var deduced_mines := {}
	var _neighbors_by_clue := {}
	var _dirty_clues := {}
	var _key_by_clue := {}
	var _entries_by_key := {}
	var _zero_keys := {}
	var _full_keys := {}

	func reveal(index: int, neighbors: Array[int], mine_set: Dictionary) -> void:
		var adjacent_mines := 0
		for neighbor in neighbors:
			if mine_set.has(neighbor):
				adjacent_mines += 1
		revealed[index] = adjacent_mines
		_neighbors_by_clue[index] = neighbors
		_dirty_clues[index] = true
		_invalidate_neighbors(neighbors)

	func mark_mine(index: int, neighbors: Array[int]) -> void:
		deduced_mines[index] = true
		_invalidate_neighbors(neighbors)

	func _invalidate_neighbors(neighbors: Array[int]) -> void:
		for neighbor in neighbors:
			if _neighbors_by_clue.has(neighbor):
				_dirty_clues[neighbor] = true

	func next_deduction(total_mines: int, total_cells: int) -> Dictionary:
		for idx: int in _dirty_clues:
			if _key_by_clue.has(idx):
				var old_key: String = _key_by_clue[idx]
				_entries_by_key.erase(old_key)
				_zero_keys.erase(old_key)
				_full_keys.erase(old_key)
			var hidden: Array[int] = []
			var remaining: int = revealed[idx]
			for neighbor: int in _neighbors_by_clue[idx]:
				if deduced_mines.has(neighbor):
					remaining -= 1
				elif not revealed.has(neighbor):
					hidden.append(neighbor)
			if hidden.is_empty():
				_neighbors_by_clue.erase(idx)
				_key_by_clue.erase(idx)
				continue
			var entry := {"cells": hidden, "count": remaining, "id": "cell:%d" % idx}
			# The sorted object has the same field names at every comparison.
			# Comparing just their values in that order preserves JSON tie breaks.
			var key := JSON.stringify([hidden, remaining, entry["id"]])
			_key_by_clue[idx] = key
			_entries_by_key[key] = entry
			if remaining == 0:
				_zero_keys[key] = true
			elif remaining == hidden.size():
				_full_keys[key] = true
		_dirty_clues.clear()
		# Adjacent rules precede subset and global deductions. Only the first
		# canonical match is needed, even when several clues became ready.
		if not _zero_keys.is_empty():
			var zero: Dictionary = _entries_by_key[_zero_keys.keys().min()]
			return {"rule": _RULE_ADJACENT_ZERO, "source_constraint_ids": [zero["id"]],
				"proven_safe": zero["cells"], "proven_mine": []}
		if not _full_keys.is_empty():
			var full: Dictionary = _entries_by_key[_full_keys.keys().min()]
			return {"rule": _RULE_ADJACENT_FULL, "source_constraint_ids": [full["id"]],
				"proven_safe": [], "proven_mine": full["cells"]}
		var keys := _entries_by_key.keys()
		keys.sort()
		var constraints: Array = []
		for key: String in keys:
			constraints.append(_entries_by_key[key])
		return MinesweeperNoGuessVerifier._apply_subset_or_global(
			constraints, total_mines, total_cells, revealed, deduced_mines)


static func _apply_subset_or_global(constraints: Array, total_mines: int,
		total_cells: int, revealed: Dictionary, deduced_mine: Dictionary) -> Dictionary:
	for a: Variant in constraints:
		var a_entry: Dictionary = a
		var a_cells: Array = a_entry["cells"]
		for b: Variant in constraints:
			var b_entry: Dictionary = b
			var b_cells: Array = b_entry["cells"]
			var diff_size := b_cells.size() - a_cells.size()
			var diff_count: int = b_entry["count"] - a_entry["count"]
			if diff_size <= 0 or (diff_count != 0 and diff_count != diff_size):
				continue
			var is_subset := true
			for cell: Variant in a_cells:
				if not b_cells.has(cell):
					is_subset = false
					break
			if not is_subset:
				continue
			var diff: Array = []
			for cell: Variant in b_cells:
				if not a_cells.has(cell):
					diff.append(cell)
			var source_ids: Array = [a_entry["id"], b_entry["id"]]
			source_ids.sort()
			if diff_count == 0:
				return {"rule": _RULE_SUBSET_DIFFERENCE, "source_constraint_ids": source_ids,
					"proven_safe": diff, "proven_mine": []}
			return {"rule": _RULE_SUBSET_DIFFERENCE, "source_constraint_ids": source_ids,
				"proven_safe": [], "proven_mine": diff}

	var remaining_mines: int = total_mines - deduced_mine.size()
	var undetermined_count := total_cells - revealed.size() - deduced_mine.size()
	if undetermined_count == 0 or (remaining_mines != 0 and remaining_mines != undetermined_count):
		return {}
	var undetermined: Array[int] = []
	for index in range(total_cells):
		if not revealed.has(index) and not deduced_mine.has(index):
			undetermined.append(index)
	if remaining_mines == 0:
		return {"rule": _RULE_GLOBAL_REMAINING, "source_constraint_ids": ["global"],
			"proven_safe": undetermined, "proven_mine": []}
	return {"rule": _RULE_GLOBAL_REMAINING, "source_constraint_ids": ["global"],
		"proven_safe": [], "proven_mine": undetermined}


static func _parse_layout(layout: Dictionary) -> Dictionary:
	if not (layout.has("width") and layout.has("height") and layout.has("mine_indices")):
		return _fail(&"layout_field_invalid", "layout must include width, height, mine_indices", {})
	var width_v: Variant = layout["width"]
	var height_v: Variant = layout["height"]
	if typeof(width_v) != TYPE_INT or int(width_v) <= 0:
		return _fail(&"layout_field_invalid", "width must be a positive integer", {})
	if typeof(height_v) != TYPE_INT or int(height_v) <= 0:
		return _fail(&"layout_field_invalid", "height must be a positive integer", {})
	var width: int = int(width_v)
	var height: int = int(height_v)
	var total_cells: int = width * height
	var mine_indices_v: Variant = layout["mine_indices"]
	if typeof(mine_indices_v) != TYPE_ARRAY:
		return _fail(&"layout_field_invalid", "mine_indices must be an array", {})
	var mine_set: Dictionary = {}
	for entry: Variant in (mine_indices_v as Array):
		if typeof(entry) != TYPE_INT:
			return _fail(&"layout_field_invalid", "mine_indices must contain only integers", {})
		var index: int = int(entry)
		if index < 0 or index >= total_cells:
			return _fail(&"layout_field_invalid", "mine_indices entry out of range", {"value": index})
		if mine_set.has(index):
			return _fail(&"layout_field_invalid", "mine_indices must not repeat", {"value": index})
		mine_set[index] = true
	return {"ok": true, "width": width, "height": height, "mine_set": mine_set}


static func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}
