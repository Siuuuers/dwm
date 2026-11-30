extends "res://scripts/application/minesweeper/GameStateMinesweeperPort.gd"

const ROUND_CONTRACT := preload("res://scripts/domain/minesweeper/MinesweeperRoundContract.gd")


func capture() -> Dictionary:
	if _game_state == null:
		return _fail(&"invalid_minesweeper_state_port", "port requires a GameState")
	var lifecycle: Object = _game_state._run_lifecycle
	var backup := _capture_save_and_contacts()
	backup["run_id"] = lifecycle.get_run_id()
	backup["day"] = 1 if lifecycle.is_scene_run() else lifecycle.get_day()
	backup["next_ordinal"] = int(_game_state.get("minesweeper_app_rounds_finished_today")) + 1
	return {"ok": true, "code": &"ok", "value": {"backup": backup}}


func _capture_save_and_contacts() -> Dictionary:
	return {"save": _game_state.to_save_dict(), "contacts": (_game_state.contacts as Dictionary).duplicate(true)}


func prepare_begin(request: Dictionary, round_id: String) -> Dictionary:
	if _game_state == null:
		return _fail(&"invalid_minesweeper_state_port", "port requires a GameState")
	var context := str(request.get("context", ""))
	var difficulty := str(request.get("difficulty", ""))
	var lifecycle: Object = _game_state._run_lifecycle
	var day: int = 1 if lifecycle.is_scene_run() else lifecycle.get_day()
	var ordinal: int = int(_game_state.get("minesweeper_app_rounds_finished_today")) + 1
	var dating_evidence: Variant = null
	if context == "app":
		if not bool(_game_state.call(&"has_minesweeper_app_round_available")):
			return _fail(&"NO_APP_ROUND_AVAILABLE", "no app round remains")
		if not bool(_game_state.call(&"can_start_minesweeper_app_round")):
			return _fail(&"NO_APP_ROUND_AVAILABLE", "an app round is already unfinished")
	else:
		var resolved := _resolve_dating_evidence()
		if not resolved.get("ok", false):
			return resolved
		dating_evidence = resolved["value"]
	var active_round := {
		"round_id": round_id,
		"run_id": lifecycle.get_run_id(),
		"context": context,
		"difficulty": difficulty,
		"day": day,
		"ordinal": ordinal,
		"dating_evidence": dating_evidence,
	}
	var clone: Object = _detached_clone()
	if clone == null:
		return _fail(&"invalid_minesweeper_state_port", "could not build a detached candidate")
	if context == "app":
		clone.call(&"start_minesweeper_app_round", difficulty)
	var candidate := {
		"gameplay": clone.call(&"to_save_dict"),
		"contacts": clone.get("contacts"),
	}
	clone.free()
	return {"ok": true, "code": &"ok", "value": {
		"candidate": candidate,
		"active_round": active_round,
		"pre_board_checkpoint_inputs": _checkpoint_inputs(),
		"start_receipt": {
			"round_id": round_id, "context": context, "difficulty": difficulty,
			"day": day, "ordinal": ordinal,
		},
	}}


func finalize_complete(prepared_completion: Dictionary, checkpoint_id: String) -> Dictionary:
	if checkpoint_id.is_empty():
		return _fail(&"invalid_checkpoint_id", "checkpoint_id must be nonempty")
	var inner: Dictionary = prepared_completion.get("value", prepared_completion) as Dictionary
	if typeof(inner.get("prepared_domain_receipt")) != TYPE_DICTIONARY:
		return _fail(&"invalid_prepared_completion", "prepared completion was not issued by this port")
	var prepared_receipt: Dictionary = inner["prepared_domain_receipt"]
	if str(prepared_receipt.get("checkpoint_id", "")) != "":
		return _fail(&"invalid_prepared_completion", "prepared receipt already carries a checkpoint id")
	var receipt := ROUND_CONTRACT.copy_completion_receipt(prepared_receipt)
	receipt["checkpoint_id"] = checkpoint_id
	var candidate: Dictionary = (inner["prepared_candidate"] as Dictionary).duplicate(true)
	var events: Array = (inner.get("domain_events", []) as Array).duplicate(true)
	return {"ok": true, "code": &"ok", "value": {
		"candidate": candidate,
		"domain_receipt": receipt,
		"domain_events": events,
		"post_result_checkpoint_inputs": _checkpoint_inputs(candidate),
	}}


func prepare_abort(active_round: Dictionary, reason: StringName, transaction_id: String) -> Dictionary:
	if _game_state == null:
		return _fail(&"invalid_minesweeper_state_port", "port requires a GameState")
	var abort_candidate := _capture_save_and_contacts()
	if str(active_round.get("context", "")) == "app":
		abort_candidate.save.minesweeper_rounds_left += 1
	return {"ok": true, "code": &"ok", "value": {
		"candidate": abort_candidate,
		"abort_receipt": {
			"round_id": str(active_round.get("round_id", "")),
			"reason": reason,
			"transaction_id": transaction_id,
		},
	}}


func commit(candidate: Dictionary) -> Dictionary:
	if _game_state == null:
		return _fail(&"invalid_minesweeper_state_port", "port requires a GameState")
	if typeof(candidate) != TYPE_DICTIONARY or candidate.is_empty():
		return _fail(&"invalid_candidate", "candidate was not issued by this port")
	var gameplay: Variant = candidate.get("gameplay")
	if typeof(gameplay) != TYPE_DICTIONARY:
		return _fail(&"invalid_candidate", "candidate was not issued by this port")
	return _apply_save_and_contacts(gameplay, candidate.get("contacts"))


func rollback(backup: Dictionary) -> Dictionary:
	if _game_state == null:
		return _fail(&"invalid_minesweeper_state_port", "port requires a GameState")
	var payload: Variant = backup.get("backup", backup)
	if typeof(payload) != TYPE_DICTIONARY:
		return _fail(&"invalid_backup", "backup was not issued by this port")
	var save: Variant = (payload as Dictionary).get("save", payload)
	if typeof(save) != TYPE_DICTIONARY:
		return _fail(&"invalid_backup", "backup was not issued by this port")
	return _apply_save_and_contacts(save, payload.get("contacts"))


func _apply_save_and_contacts(save: Dictionary, contacts: Variant) -> Dictionary:
	var applied: Dictionary = _game_state.apply_save_dict(save)
	if applied.get("ok", false) and contacts is Dictionary:
		_game_state.set("contacts", (contacts as Dictionary).duplicate(true))
	return applied


func latch_fatal(failure: Dictionary) -> Dictionary:
	if _gate == null:
		return _fail(&"mutation_gate_not_configured", "")
	return _gate.call(&"latch_fatal", failure)


func is_fatal_latched() -> bool:
	if _gate == null:
		return false
	return bool(_gate.call(&"is_fatal_latched"))


func guard_external(operation_id: StringName) -> Dictionary:
	if _gate == null:
		return _fail(&"mutation_gate_not_configured", "")
	return _gate.call(&"guard_external", operation_id)



func _resolve_dating_evidence() -> Dictionary:
	var plan: Variant = _game_state._run_lifecycle.capture_active_plan().value.active_resolution_plan
	if typeof(plan) != TYPE_DICTIONARY:
		return _fail(&"DATING_ROUTE_NOT_ACTIVE", "no active resolution plan")
	var stages: Variant = (plan as Dictionary).get("stages", [])
	if typeof(stages) != TYPE_ARRAY:
		return _fail(&"DATING_ROUTE_NOT_ACTIVE", "resolution plan carries no stages")
	var superseded: Array = _superseded_entry_ids(plan as Dictionary)
	for stage: Variant in stages:
		if typeof(stage) != TYPE_DICTIONARY:
			continue
		var stage_record := stage as Dictionary
		var stage_is_pair := str(stage_record.get("stage_id", "")) == "twofriends_if_deferred"
		if stage_is_pair and str(stage_record.get("state", "")) == "active":
			return _superseded_group_evidence(
				plan as Dictionary, superseded, str(stage_record.get("transaction_id", "")))
		for substage_value: Variant in (stage_record.get("substages", []) as Array):
			if typeof(substage_value) != TYPE_DICTIONARY:
				continue
			var record := substage_value as Dictionary
			if str(record.get("state", "")) != "active":
				continue
			var substage_id := str(record.get("substage_id", ""))
			if not substage_id.begins_with("surviving_date:"):
				continue
			var parts: PackedStringArray = substage_id.split(":")
			var entry_id := parts[3] if parts.size() == 4 else ""
			if entry_id in superseded:
				continue
			var friend_ids := _committed_participants(plan as Dictionary, entry_id)
			if friend_ids.is_empty() or friend_ids.size() > 2:
				continue
			return {"ok": true, "code": &"ok", "value": {
				"entry_id": entry_id,
				"route_transaction_id": str(record.get("transaction_id", "")),
				"friend_ids": friend_ids,
			}}
	return _fail(&"DATING_ROUTE_NOT_ACTIVE", "no active route substage")


func _superseded_entry_ids(plan: Dictionary) -> Array:
	for stage_value: Variant in (plan.get("stages", []) as Array):
		if typeof(stage_value) != TYPE_DICTIONARY:
			continue
		var stage := stage_value as Dictionary
		if str(stage.get("stage_id", "")) != "hospital_if_triggered":
			continue
		var receipt: Variant = stage.get("receipt")
		if typeof(receipt) != TYPE_DICTIONARY:
			return []
		var value: Variant = (receipt as Dictionary).get("value")
		if typeof(value) != TYPE_DICTIONARY:
			return []
		var ids: Variant = (value as Dictionary).get("superseded_entry_ids", [])
		return (ids as Array) if typeof(ids) == TYPE_ARRAY else []
	return []


func _superseded_group_evidence(
		plan: Dictionary, superseded: Array, stage_transaction_id: String) -> Dictionary:
	var aggregate: Dictionary = plan.get("committed_schedule", {}) as Dictionary
	for entry_value: Variant in (aggregate.get("entries", []) as Array):
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry := entry_value as Dictionary
		if str(entry.get("action_kind", "")) != "group":
			continue
		var entry_id := str(entry.get("schedule_entry_id", ""))
		if not (entry_id in superseded):
			continue
		var friend_ids := _committed_participants(plan, entry_id)
		if friend_ids.is_empty() or friend_ids.size() > 2:
			continue
		return {"ok": true, "code": &"ok", "value": {
			"entry_id": entry_id,
			"route_transaction_id": stage_transaction_id,
			"friend_ids": friend_ids,
		}}
	return _fail(&"DATING_ROUTE_NOT_ACTIVE", "no superseded group entry for the pair stage")


func _committed_participants(plan: Dictionary, entry_id: String) -> Array:
	var aggregate: Dictionary = plan.get("committed_schedule", {}) as Dictionary
	for entry_value: Variant in (aggregate.get("entries", []) as Array):
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry := entry_value as Dictionary
		if str(entry.get("schedule_entry_id", "")) != entry_id:
			continue
		var out: Array = []
		for fid: Variant in (entry.get("participants", []) as Array):
			var text := str(fid)
			if text != "" and not out.has(text):
				out.append(text)
		return out
	return []


func _checkpoint_inputs(candidate: Dictionary = {}) -> Dictionary:
	var snapshot_input: Dictionary = _game_state.capture_run_snapshot_with_contacts(candidate.contacts) \
		if candidate.get("contacts") is Dictionary else _game_state.capture_run_snapshot_input()
	if not candidate.is_empty():
		var gameplay_section: Dictionary = candidate.get("gameplay", candidate)
		var gameplay: Dictionary = snapshot_input.gameplay
		for key: Variant in gameplay_section:
			if gameplay.has(key):
				gameplay[key] = gameplay_section[key]
	return {
		"snapshot_input": snapshot_input,
		"dialogic_checkpoint": {},
		"route_id": "main",
		"active_app_id": null,
		"audio_context": {},
		"content_version": 1,
	}
