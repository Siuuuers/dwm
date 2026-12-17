class_name MinesweeperNoGuessVerifier
extends RefCounted


const _SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")

const _RULE_ADJACENT_ZERO := &"adjacent_zero"
const _RULE_ADJACENT_FULL := &"adjacent_full"
const _RULE_SUBSET_DIFFERENCE := &"subset_difference"
const _RULE_GLOBAL_REMAINING := &"global_remaining"


static func verify(layout: Dictionary, forced_cell: int, operation_budget: int) -> Dictionary:
	return _solve(layout, forced_cell, operation_budget, true)


static func check_candidate(layout: Dictionary, forced_cell: int, operation_budget: int) -> Dictionary:
	return _solve(layout, forced_cell, operation_budget, false)


static func _solve(layout: Dictionary, forced_cell: int, operation_budget: int, record_proof: bool) -> Dictionary:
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
			return _certified_result(trace) if record_proof else {"ok": true, "code": &"ok"}

		var deduction := clues.next_deduction(total_mines, total_cells)

		if deduction.is_empty():
			return _fail(&"guess_required",
				"no allowed rule can make further progress; the layout requires guessing beyond this point", {})

		if operation_budget == 0:
			return _fail(&"generation_budget_exhausted",
				"the verifier exhausted its operation budget before certifying the layout", {})

		operation_budget -= 1
		if record_proof:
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
	var trace_text := JSON.stringify(trace, "", true)
	return {"ok": true, "code": &"ok", "value": {
		"certified": true, "operation_count": trace.size(),
		"proof_trace": trace,
		"proof_trace_sha256": trace_text.sha256_text(),
	}, "receipt": {}}


class _VisibleClues:
	var revealed := {}
	var deduced_mines := {}
	var _open := {}
	var _dirty := {}
	var _zero := {}
	var _full := {}

	func reveal(index: int, neighbors: Array[int], mine_set: Dictionary) -> void:
		revealed[index] = true
		var hidden: Array[int] = []
		var remaining := 0
		for neighbor in neighbors:
			if revealed.has(neighbor):
				_resolve(neighbor, index, false)
			elif not deduced_mines.has(neighbor):
				hidden.append(neighbor)
				if mine_set.has(neighbor):
					remaining += 1
		if not hidden.is_empty():
			_open[index] = {"cells": hidden, "count": remaining, "id": "cell:%d" % index}
			_dirty[index] = true

	func mark_mine(index: int, neighbors: Array[int]) -> void:
		deduced_mines[index] = true
		for neighbor in neighbors:
			if revealed.has(neighbor):
				_resolve(neighbor, index, true)

	func _resolve(clue: int, cell: int, mine: bool) -> void:
		var entry: Dictionary = _open[clue]
		entry.cells.erase(cell)
		if mine:
			entry.count -= 1
		_dirty[clue] = true

	func next_deduction(total_mines: int, total_cells: int) -> Dictionary:
		for idx: int in _dirty:
			var entry: Dictionary = _open[idx]
			if entry.has("key"):
				_zero.erase(entry.key)
				_full.erase(entry.key)
			if entry.cells.is_empty():
				_open.erase(idx)
				continue
			if entry.count != 0 and entry.count != entry.cells.size():
				entry.erase("key")
				continue
			entry.key = _constraint_key(entry, idx)
			if entry.count == 0:
				_zero[entry.key] = entry
			else:
				_full[entry.key] = entry
		_dirty.clear()
		if not _zero.is_empty():
			var zero: Dictionary = _zero[_zero.keys().min()]
			return {"rule": _RULE_ADJACENT_ZERO, "source_constraint_ids": [zero.id],
				"proven_safe": zero.cells.duplicate(), "proven_mine": []}
		if not _full.is_empty():
			var full: Dictionary = _full[_full.keys().min()]
			return {"rule": _RULE_ADJACENT_FULL, "source_constraint_ids": [full.id],
				"proven_safe": [], "proven_mine": full.cells.duplicate()}
		for idx: int in _open:
			var entry: Dictionary = _open[idx]
			if not entry.has("key"):
				entry.key = _constraint_key(entry, idx)
		var constraints := _open.values()
		constraints.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.key < b.key)
		return MinesweeperNoGuessVerifier._apply_subset_or_global(
			constraints, total_mines, total_cells, revealed, deduced_mines)


	func _constraint_key(entry: Dictionary, idx: int) -> String:
		return JSON.stringify(entry.cells) + str(entry.count) + str(idx)


static func _apply_subset_or_global(constraints: Array, total_mines: int,
		total_cells: int, revealed: Dictionary, deduced_mine: Dictionary) -> Dictionary:
	var constraints_by_cell := {}
	for entry: Dictionary in constraints:
		for cell: int in entry.cells:
			if not constraints_by_cell.has(cell):
				constraints_by_cell[cell] = []
			constraints_by_cell[cell].append(entry)
	for a_entry: Dictionary in constraints:
		var a_cells: Array = a_entry["cells"]
		for b_entry: Dictionary in constraints_by_cell[a_cells[0]]:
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
