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
	if operation_budget < 0:
		return _fail(&"invalid_operation_budget", "operation_budget must be a nonnegative integer")
	var parsed := _SCHEMA.parse_mine_set(layout)
	if not parsed.get("ok", false):
		parsed.details.erase("field")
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
	var batch := not record_proof and operation_budget >= total_cells
	var clues := _VisibleClues.new(batch)

	clues.resolved[forced_cell] = true
	clues.add_clue(forced_cell, width, height, mine_set)

	while true:
		if clues.resolved.size() - clues.marked_mines == total_cells - total_mines:
			return _certified_result(trace) if record_proof else {"ok": true, "code": &"ok"}

		var deduction := clues.next_deduction(total_mines, width, height)

		if deduction.is_empty():
			return _fail(&"guess_required",
				"no allowed rule can make further progress; the layout requires guessing beyond this point")

		if operation_budget == 0:
			return _fail(&"generation_budget_exhausted",
				"the verifier exhausted its operation budget before certifying the layout")

		operation_budget -= 1
		if record_proof:
			trace.append(deduction)
		for idx: int in deduction.proven_mine:
			if not mine_set.has(idx):
				return _fail(&"internal_deduction_unsound",
					"a cell proven mine by an allowed rule was actually safe", {"cell_index": idx})
			clues.mark_mine(idx, _SCHEMA.neighbors(idx, width, height))
		for idx: int in deduction.proven_safe:
			if mine_set.has(idx):
				return _fail(&"internal_deduction_unsound",
					"a cell proven safe by an allowed rule was actually a mine", {"cell_index": idx})
			clues.resolved[idx] = true
		for idx: int in deduction.proven_safe:
			clues.add_clue(idx, width, height, mine_set)
	return _fail(&"unreachable", "the verification fixpoint loop must always return from within the loop")


static func _certified_result(trace: Array) -> Dictionary:
	var trace_text := JSON.stringify(trace, "", true)
	return {"ok": true, "code": &"ok", "value": {
		"certified": true, "operation_count": trace.size(),
		"proof_trace": trace,
		"proof_trace_sha256": trace_text.sha256_text(),
	}, "receipt": {}}


class _VisibleClues:
	var resolved := {}
	var marked_mines := 0
	var _open := {}
	# Only proof clues with all safe or all mined cells need a new sort key.
	# Resolving more cells can only shrink such a clue or empty it.
	var _dirty := {}
	var _zero := {}
	var _full := {}
	var batch: bool

	func _init(batch_mode: bool) -> void:
		batch = batch_mode

	func add_clue(index: int, width: int, height: int, mine_set: Dictionary) -> void:
		if batch: _zero.erase(index)
		var neighbors := _SCHEMA.neighbors(index, width, height)
		var hidden_count := 0
		var remaining := 0
		for neighbor in neighbors:
			if resolved.has(neighbor):
				if _open.has(neighbor): _resolve(neighbor, index, false)
			else:
				neighbors[hidden_count] = neighbor
				hidden_count += 1
				if mine_set.has(neighbor):
					remaining += 1
		if hidden_count > 0:
			neighbors.resize(hidden_count)
			var ready := remaining == 0 or remaining == hidden_count
			if batch and ready:
				_queue_ready(neighbors, remaining)
				return
			_open[index] = {&"cells": neighbors, &"count": remaining, &"index": index}
			if ready:
				_dirty[index] = true

	func mark_mine(index: int, neighbors: Array[int]) -> void:
		resolved[index] = true
		marked_mines += 1
		if batch: _full.erase(index)
		for neighbor in neighbors:
			if _open.has(neighbor):
				_resolve(neighbor, index, true)

	func _resolve(clue: int, cell: int, mine: bool) -> void:
		var entry: Dictionary = _open[clue]
		var cells: Array[int] = entry.cells
		cells.erase(cell)
		if mine:
			entry.count -= 1
		var remaining: int = entry.count
		if remaining != 0 and remaining != cells.size(): return
		if batch:
			_queue_ready(cells, remaining)
			_open.erase(clue)
		else:
			_dirty[clue] = true

	func _queue_ready(cells: Array[int], count: int) -> void:
		var ready := _zero if count == 0 else _full
		for cell in cells: ready[cell] = true

	func next_deduction(total_mines: int, width: int, height: int) -> Dictionary:
		for idx: int in _dirty:
			var entry: Dictionary = _open[idx]
			if entry.has(&"key"):
				_zero.erase(entry.key)
				_full.erase(entry.key)
			if entry.cells.is_empty():
				_open.erase(idx)
				continue
			var ready := _zero if entry.count == 0 else _full
			entry.key = MinesweeperNoGuessVerifier._constraint_key(entry)
			ready[entry.key] = entry
		_dirty.clear()
		if not _zero.is_empty() or not _full.is_empty():
			if batch:
				var result := {"proven_safe": _zero.keys(), "proven_mine": _full.keys()}
				_zero.clear()
				_full.clear()
				return result
			var safe := not _zero.is_empty()
			var choices := _zero if safe else _full
			var key: String = choices.keys().min()
			var chosen: Dictionary = choices[key]
			choices.erase(key)
			_open.erase(chosen.index)
			var cells: Array = chosen.cells
			return {"rule": _RULE_ADJACENT_ZERO if safe else _RULE_ADJACENT_FULL,
				"source_constraint_ids": ["cell:%d" % chosen.index],
				"proven_safe": cells if safe else [], "proven_mine": [] if safe else cells}
		return MinesweeperNoGuessVerifier._apply_subset_or_global(
			_open, total_mines - marked_mines, width, height, resolved, batch)


static func _constraint_key(entry: Dictionary) -> String:
	return JSON.stringify(entry.cells) + str(entry.count) + str(entry.index)


static func _is_subset(cells: Array, other: Array) -> bool:
	for cell in cells:
		if not other.has(cell): return false
	return true


static func _apply_subset_or_global(constraints: Dictionary, remaining_mines: int,
		width: int, height: int, resolved: Dictionary, batch: bool) -> Dictionary:
	var safe_cells := {}
	var mine_cells := {}
	var first := {}
	var second := {}
	for clue: int in constraints:
		var a_entry: Dictionary = constraints[clue]
		var a_cells: Array[int] = a_entry.cells
		var a_count: int = a_entry.count
		for neighbor in _SCHEMA.neighbors(a_cells[0], width, height):
			if not constraints.has(neighbor): continue
			var b_entry: Dictionary = constraints[neighbor]
			var b_cells: Array[int] = b_entry.cells
			var diff_size := b_cells.size() - a_cells.size()
			if diff_size <= 0: continue
			var diff_count: int = b_entry.count - a_count
			if diff_count != 0 and diff_count != diff_size:
				continue
			if not _is_subset(a_cells, b_cells): continue
			if batch:
				var targets := safe_cells if diff_count == 0 else mine_cells
				for cell: int in b_cells:
					if not a_cells.has(cell):
						targets[cell] = true
				continue
			if first.is_empty() or _constraint_key(a_entry) < _constraint_key(first) \
					or (a_entry.index == first.index and _constraint_key(b_entry) < _constraint_key(second)):
				first = a_entry
				second = b_entry
	if not safe_cells.is_empty() or not mine_cells.is_empty():
		return {"proven_safe": safe_cells.keys(), "proven_mine": mine_cells.keys()}
	if not first.is_empty():
		var diff: Array = []
		for cell: int in second.cells:
			if not first.cells.has(cell):
				diff.append(cell)
		var source_ids: Array = ["cell:%d" % first.index, "cell:%d" % second.index]
		source_ids.sort()
		var safe: bool = first.count == second.count
		return {"rule": _RULE_SUBSET_DIFFERENCE, "source_constraint_ids": source_ids,
			"proven_safe": diff if safe else [], "proven_mine": [] if safe else diff}

	var total_cells := width * height
	var undetermined_count := total_cells - resolved.size()
	if undetermined_count == 0 or (remaining_mines != 0 and remaining_mines != undetermined_count):
		return {}
	var undetermined: Array[int] = []
	for index in range(total_cells):
		if not resolved.has(index):
			undetermined.append(index)
	return {"rule": _RULE_GLOBAL_REMAINING, "source_constraint_ids": ["global"],
		"proven_safe": undetermined if remaining_mines == 0 else [],
		"proven_mine": [] if remaining_mines == 0 else undetermined}


static func _fail(code: StringName, message: String, details: Dictionary = {}) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}
