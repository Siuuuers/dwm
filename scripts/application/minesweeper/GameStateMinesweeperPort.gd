class_name GameStateMinesweeperPort
extends RefCounted


const GAME_STATE_SCRIPT_PATH := "res://autoload/GameState.gd"
const COUNTER_KEYS: Array[String] = ["money", "app_rounds", "pressure"]

const _COMPLETION_TASK_IDS := {
	"exploded": [],
	"cleared": ["complete_%s"],
	"perfect": ["complete_%s", "perfect_%s"],
	"no_flag": ["complete_%s", "no_flag_finish"],
	"foresight": ["complete_%s", "foresight_finish"],
}

var _game_state: Object = null
var _gate: Object = null


func _init(game_state: Object = null) -> void:
	_game_state = game_state


func configure(mutation_gate: Object) -> Dictionary:
	if _game_state == null:
		return _fail(&"invalid_minesweeper_state_port", "port requires a GameState")
	if mutation_gate == null:
		return _fail(&"invalid_mutation_gate", "gate contract incomplete")
	for method in ["guard_external", "latch_fatal", "is_fatal_latched"]:
		if not mutation_gate.has_method(method):
			return _fail(&"invalid_mutation_gate", "missing method: " + method)
	if not _game_state.has_method("get_mutation_gate_instance_id"):
		return _fail(&"invalid_minesweeper_state_port", "GameState cannot report its gate identity")
	var retained: int = int(_game_state.call(&"get_mutation_gate_instance_id"))
	if retained != mutation_gate.get_instance_id():
		return _fail(&"mutation_gate_identity_mismatch", "GameState retained another gate")
	if _gate != null:
		if _gate == mutation_gate:
			return {"ok": true, "code": &"ok",
				"value": {"gate_instance_id": _gate.get_instance_id(), "already_configured": true},
				"receipt": {}}
		return _fail(&"mutation_gate_already_configured", "")
	_gate = mutation_gate
	return {"ok": true, "code": &"ok",
		"value": {"gate_instance_id": _gate.get_instance_id(), "already_configured": false},
		"receipt": {}}


func prepare_complete(active_round: Dictionary, result: Dictionary, transaction_id: String) -> Dictionary:
	if _game_state == null:
		return _fail(&"invalid_minesweeper_state_port", "port requires a GameState")
	var context := str(active_round.get("context", ""))
	var difficulty := str(active_round.get("difficulty", ""))
	var outcome := str(result.get("outcome", ""))
	var reasons: Array = []
	if result.has("perfect_reasons"):
		if not result.perfect_reasons is Array:
			return _fail(&"invalid_perfect_reasons", "reasons must be an array")
		for reason: Variant in result.perfect_reasons:
			if not reason is String or reason not in ["efficiency_gt_100", "efficiency_gte_100", "no_flag"] or reasons.has(reason):
				return _fail(&"invalid_perfect_reasons", "reasons must be distinct known qualifiers")
			reasons.append(reason)
		if reasons.has("efficiency_gt_100") and reasons.has("efficiency_gte_100"):
			return _fail(&"invalid_perfect_reasons", "one rule version supplies the efficiency qualifier")
		if (outcome == "perfect") != (not reasons.is_empty()):
			return _fail(&"invalid_perfect_reasons", "derived qualifiers must agree with Perfect outcome")
	var task_ids := _task_ids_for(outcome, difficulty)
	if reasons.has("no_flag"): task_ids.append("no_flag_finish")
	if reasons.has("efficiency_gt_100") or reasons.has("efficiency_gte_100"): task_ids.append("foresight_finish")
	var clone: Object = _detached_clone()
	if clone == null:
		return _fail(&"invalid_minesweeper_state_port", "could not build a detached candidate")
	var before := _counters(clone)
	var receipts_before: Dictionary = _game_state.contacts.get("transaction_receipts", {})
	if context == "app":
		clone.call(&"finish_minesweeper_app_round", {
			"context": "app", "difficulty": difficulty, "outcome": outcome, "task_ids": task_ids,
		})
	else:
		clone.call(&"clear_unfinished_minesweeper_round")
	var after := _counters(clone)
	var receipts_after: Dictionary = ((clone.get("contacts") as Dictionary) \
		.get("transaction_receipts", {})) as Dictionary
	var group_activation_id: Variant = null
	var message_ids: Array = []
	for tid: Variant in receipts_after:
		if receipts_before.has(tid):
			continue
		var kind := str((receipts_after[tid] as Dictionary).get("kind", ""))
		if kind == "activate_group":
			group_activation_id = str(tid)
		elif kind == "offer_solo":
			message_ids.append(str(tid))
	message_ids.sort()
	var candidate := {
		"gameplay": clone.call(&"to_save_dict"),
		"contacts": clone.get("contacts"),
	}
	if _game_state.has_method("frozen_contacts_contexts_enabled") and _game_state.frozen_contacts_contexts_enabled():
		var frozen := preload("res://scripts/narrative/ContactsFrozenContext.gd").capture_candidate(
			_game_state.contacts, candidate.contacts, candidate.gameplay, int(_game_state.day))
		if not frozen.ok:
			clone.free()
			return frozen
		candidate.gameplay = frozen.value
	var claimed: Array = []
	for tid: Variant in task_ids:
		if (clone.get("minesweeper_task_rewards_claimed") as Dictionary).has(str(tid)):
			claimed.append(str(tid))
	clone.free()
	var deltas := {}
	for key: String in COUNTER_KEYS:
		deltas[key] = int(after[key]) - int(before[key])
	if context != "app":
		for key: String in ["money", "app_rounds"]:
			deltas[key] = 0
		claimed = []
	var receipt := {
		"transaction_id": transaction_id,
		"round_id": str(active_round.get("round_id", "")),
		"context": context,
		"difficulty": difficulty,
		"outcome": outcome,
		"counter_deltas": deltas,
		"task_ids": claimed,
		"effect_transaction_ids": [],
		"message_transaction_ids": message_ids,
		"group_activation_transaction_id": group_activation_id,
		"dating_outcome_id": null if context == "app" else "%s:%s" % [str(active_round.get("round_id", "")), outcome],
		"checkpoint_id": "",
	}
	var events: Array[Dictionary] = [{
		"event_id": "round_completed",
		"round_id": str(active_round.get("round_id", "")),
		"context": context,
		"difficulty": difficulty,
		"outcome": outcome,
	}]
	return {"ok": true, "code": &"ok", "value": {
		"prepared_candidate": candidate,
		"prepared_domain_receipt": receipt,
		"domain_events": events,
	}}


func commit_desktop_completion(candidate: Dictionary) -> Dictionary:
	if _gate == null or not _gate.is_internal_owner_active(&"causal_transaction"):
		return _fail(&"causal_transaction_lease_required", "")
	if not candidate.get("gameplay") is Dictionary or not candidate.get("contacts") is Dictionary:
		return _fail(&"invalid_candidate", "completion requires gameplay and contacts")
	if int(candidate.gameplay.get("day", -1)) != int(_game_state.day):
		return _fail(&"completion_day_mismatch", "")
	_game_state.call(&"_apply_gameplay_silent", candidate.gameplay)
	_game_state.set("contacts", candidate.contacts.duplicate(true))
	_game_state.call(&"clear_unfinished_minesweeper_round")
	return {"ok": true}


func publish_desktop_completion(receipt: Dictionary, events: Array) -> Dictionary:
	var published := publish(receipt, events)
	if not published.get("ok", false): return published
	_game_state.emit_signal("money_changed", int(_game_state.money))
	_game_state.emit_signal("coins_changed", int(_game_state.coins))
	for stat_id in ["pressure"]:
		_game_state.emit_signal("stat_changed", stat_id, int(_game_state.get_stat(stat_id)),
			int(_game_state.call(&"_stat_min", stat_id)), int(_game_state.call(&"_stat_max", stat_id)))
	return published


func publish(receipt: Dictionary, domain_events: Array) -> Dictionary:
	if _game_state == null:
		return _fail(&"invalid_minesweeper_state_port", "port requires a GameState")
	if typeof(receipt) != TYPE_DICTIONARY or str(receipt.get("round_id", "")) == "":
		return _fail(&"invalid_publication", "receipt requires a round_id")
	for event: Variant in domain_events:
		if typeof(event) != TYPE_DICTIONARY:
			return _fail(&"invalid_publication", "every domain event must be a Dictionary")
		var record := event as Dictionary
		if str(record.get("event_id", "")) == "":
			return _fail(&"invalid_publication", "every domain event requires an event_id")
		if str(record.get("round_id", "")) != str(receipt.get("round_id", "")):
			return _fail(&"invalid_publication", "domain event disagrees with the receipt round_id")
	for event: Variant in domain_events:
		var record := event as Dictionary
		match str(record.get("event_id", "")):
			"round_started":
				_game_state.emit_signal("minesweeper_rounds_changed",
					int(_game_state.call(&"get_minesweeper_display_rounds_left")),
					int(_game_state.call(&"get_minesweeper_display_rounds_max")))
			"round_completed":
				_game_state.emit_signal("minesweeper_rounds_changed",
					int(_game_state.call(&"get_minesweeper_display_rounds_left")),
					int(_game_state.call(&"get_minesweeper_display_rounds_max")))
				if _game_state.minesweeper_reward_changed.has_connections():
					_game_state.emit_signal("minesweeper_reward_changed", receipt.duplicate(true))
	_game_state.emit_signal("save_relevant_state_changed")
	return {"ok": true, "code": &"ok", "value": {"published": true}}


func _detached_clone() -> Object:
	var clone: Object = load(GAME_STATE_SCRIPT_PATH).new()
	if clone == null:
		return null
	clone.call(&"reset_game")
	clone.call(&"apply_save_dict", _game_state.call(&"to_save_dict"))
	clone.set("contacts", (_game_state.get("contacts") as Dictionary).duplicate(true))
	return clone


func _counters(target: Object) -> Dictionary:
	return {
		"money": int(target.get("money")),
		"app_rounds": int(target.get("minesweeper_app_rounds_finished_today")),
		"pressure": int(target.call(&"get_stat", "pressure")),
	}


func _task_ids_for(outcome: String, difficulty: String) -> Array:
	var ids: Array = []
	for template: Variant in _COMPLETION_TASK_IDS.get(outcome, []):
		var text := str(template)
		ids.append(text % difficulty if text.contains("%s") else text)
	return ids


func _fail(code: StringName, message: String) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": {}, "receipt": {}}



func prepare_scene_complete(difficulty: String, board: Dictionary) -> Dictionary:
	if _game_state == null or difficulty not in ["beginner", "intermediate", "expert"] \
			or not board.get("terminal", false) or board.get("outcome") not in ["cleared", "exploded"]:
		return _fail(&"scene_round_reward_invalid", "terminal app board required")
	var reasons: Array = preload("res://scripts/domain/minesweeper/BoardPerformance.gd").perfect_reasons(board)
	var outcome: String = "perfect" if not reasons.is_empty() else str(board.outcome)
	var tasks := _task_ids_for(outcome, difficulty)
	if reasons.has("no_flag"): tasks.append("no_flag_finish")
	if reasons.has("efficiency_gt_100") or reasons.has("efficiency_gte_100"): tasks.append("foresight_finish")
	return _game_state._prepare_scene_round_reward({"difficulty": difficulty, "outcome": outcome, "task_ids": tasks})
