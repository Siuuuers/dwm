class_name MinesweeperNoGuessVerifier
extends RefCounted


const _SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")
const _CANONICAL_JSON := preload("res://scripts/validation/CanonicalJsonWriter.gd")

const _ZERO_PRIORITY := 0
const _FULL_PRIORITY := 1
const _OTHER_PRIORITY := 2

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

	var revealed: Dictionary = {}
	var deduced_mine: Dictionary = {}
	var trace: Array = []
	var changed_cells := [forced_cell]
	var clues := {}
	var ordered_clues := []
	var neighbors_by_cell := {}

	revealed[forced_cell] = _true_count(forced_cell, mine_set, width, height, neighbors_by_cell)

	while true:
		if revealed.size() == total_cells - total_mines:
			return _certified_result(trace)

		_refresh_constraints(changed_cells, revealed, deduced_mine, width, height, clues, ordered_clues, neighbors_by_cell)
		changed_cells.clear()
		var deduction := _apply_rules(ordered_clues, total_mines, deduced_mine.size(), total_cells, revealed, deduced_mine)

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
			changed_cells.append(idx)
			revealed[idx] = _true_count(idx, mine_set, width, height, neighbors_by_cell)
		for cell: Variant in (deduction["proven_mine"] as Array):
			var idx: int = int(cell)
			if not mine_set.has(idx):
				return _fail(&"internal_deduction_unsound",
					"a cell proven mine by an allowed rule was actually safe", {"cell_index": idx})
			changed_cells.append(idx)
			deduced_mine[idx] = true
	return _fail(&"unreachable", "the verification fixpoint loop must always return from within the loop", {})


static func _certified_result(trace: Array) -> Dictionary:
	var trace_text := _CANONICAL_JSON.stringify(trace)
	if not trace_text.get("ok", false):
		return _fail(&"proof_trace_not_canonicalizable", "the proof trace could not be canonicalized", {})
	return {"ok": true, "code": &"ok", "value": {
		"certified": true, "operation_count": trace.size(),
		"proof_trace": trace,
		"proof_trace_sha256": String(trace_text["value"]).sha256_text(),
	}, "receipt": {}}


static func _refresh_constraints(changed_cells: Array, revealed: Dictionary, deduced_mine: Dictionary,
		width: int, height: int, clues: Dictionary, ordered_clues: Array, neighbors_by_cell: Dictionary) -> void:
	var affected := {}
	for cell: int in changed_cells:
		if revealed.has(cell):
			affected[cell] = true
		for neighbor: int in _neighbors(cell, width, height, neighbors_by_cell):
			if clues.has(neighbor):
				affected[neighbor] = true

	for idx: int in affected:
		if clues.has(idx):
			ordered_clues.remove_at(ordered_clues.bsearch(clues[idx]))
		var hidden: Array[int] = []
		var known_mines := 0
		for neighbor: int in _neighbors(idx, width, height, neighbors_by_cell):
			if deduced_mine.has(neighbor):
				known_mines += 1
			elif not revealed.has(neighbor):
				hidden.append(neighbor)
		if hidden.is_empty():
			clues.erase(idx)
			continue
		hidden.sort()
		var entry := {"id": "cell:%d" % idx, "cells": hidden, "count": int(revealed[idx]) - known_mines}
		var key := JSON.stringify(entry, "", true)
		var priority := _OTHER_PRIORITY
		if entry.count == 0:
			priority = _ZERO_PRIORITY
		elif entry.count == hidden.size():
			priority = _FULL_PRIORITY
		var ranked := [priority, key, entry]
		clues[idx] = ranked
		ordered_clues.insert(ordered_clues.bsearch(ranked), ranked)


static func _apply_rules(ordered_clues: Array, total_mines: int, deduced_mine_count: int,
		total_cells: int, revealed: Dictionary, deduced_mine: Dictionary) -> Dictionary:
	if not ordered_clues.is_empty():
		var first: Array = ordered_clues[0]
		var entry: Dictionary = first[2]
		if first[0] == _ZERO_PRIORITY:
			return {"rule": _RULE_ADJACENT_ZERO, "source_constraint_ids": [entry.id],
				"proven_safe": entry.cells, "proven_mine": []}
		if first[0] == _FULL_PRIORITY:
			return {"rule": _RULE_ADJACENT_FULL, "source_constraint_ids": [entry.id],
				"proven_safe": [], "proven_mine": entry.cells}

	var constraints := []
	for ranked: Array in ordered_clues:
		constraints.append(ranked[2])
	var cell_sets: Dictionary = {}
	for constraint: Variant in constraints:
		var entry: Dictionary = constraint
		cell_sets[entry["id"]] = _as_set(entry["cells"])
	for a: Variant in constraints:
		var a_entry: Dictionary = a
		var a_cells: Array = a_entry["cells"]
		var a_set: Dictionary = cell_sets[a_entry["id"]]
		for b: Variant in constraints:
			var b_entry: Dictionary = b
			if a_entry["id"] == b_entry["id"]:
				continue
			var b_cells: Array = b_entry["cells"]
			if a_cells.size() >= b_cells.size():
				continue
			var b_set: Dictionary = cell_sets[b_entry["id"]]
			var is_subset := true
			for cell: Variant in a_cells:
				if not b_set.has(cell):
					is_subset = false
					break
			if not is_subset:
				continue
			var diff: Array = []
			for cell: Variant in b_cells:
				if not a_set.has(cell):
					diff.append(cell)
			diff.sort()
			var diff_count: int = int(b_entry["count"]) - int(a_entry["count"])
			var source_ids: Array = [a_entry["id"], b_entry["id"]]
			source_ids.sort()
			if diff_count == 0:
				return {"rule": _RULE_SUBSET_DIFFERENCE, "source_constraint_ids": source_ids,
					"proven_safe": diff, "proven_mine": []}
			if diff_count == diff.size():
				return {"rule": _RULE_SUBSET_DIFFERENCE, "source_constraint_ids": source_ids,
					"proven_safe": [], "proven_mine": diff}

	var remaining_mines: int = total_mines - deduced_mine_count
	var undetermined: Array[int] = []
	for index in range(total_cells):
		if not revealed.has(index) and not deduced_mine.has(index):
			undetermined.append(index)
	if not undetermined.is_empty():
		if remaining_mines == 0:
			return {"rule": _RULE_GLOBAL_REMAINING, "source_constraint_ids": ["global"],
				"proven_safe": undetermined, "proven_mine": []}
		if remaining_mines == undetermined.size():
			return {"rule": _RULE_GLOBAL_REMAINING, "source_constraint_ids": ["global"],
				"proven_safe": [], "proven_mine": undetermined}

	return {}



static func _as_set(array: Array) -> Dictionary:
	var set: Dictionary = {}
	for item: Variant in array:
		set[item] = true
	return set


static func _neighbors(index: int, width: int, height: int, neighbors_by_cell: Dictionary) -> Array[int]:
	if not neighbors_by_cell.has(index):
		neighbors_by_cell[index] = _SCHEMA.neighbors(index, width, height)
	return neighbors_by_cell[index]


static func _true_count(index: int, mine_set: Dictionary, width: int, height: int, neighbors_by_cell: Dictionary) -> int:
	var count := 0
	for neighbor: int in _neighbors(index, width, height, neighbors_by_cell):
		if mine_set.has(neighbor):
			count += 1
	return count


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
	var seen: Dictionary = {}
	var mine_set: Dictionary = {}
	for entry: Variant in (mine_indices_v as Array):
		if typeof(entry) != TYPE_INT:
			return _fail(&"layout_field_invalid", "mine_indices must contain only integers", {})
		var index: int = int(entry)
		if index < 0 or index >= total_cells:
			return _fail(&"layout_field_invalid", "mine_indices entry out of range", {"value": index})
		if seen.has(index):
			return _fail(&"layout_field_invalid", "mine_indices must not repeat", {"value": index})
		seen[index] = true
		mine_set[index] = true
	return {"ok": true, "width": width, "height": height, "mine_set": mine_set}


static func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}
