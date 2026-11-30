extends "res://scripts/domain/desktop/DesktopConsequenceState.gd"

const _RECOVERY_PAYLOAD_KEYS_ACTION: Array[String] = [
	"source_kind", "action_receipt", "run_revision_before", "participant_snapshot_ids",
]
const _RECOVERY_PAYLOAD_KEYS_SCHEDULE: Array[String] = [
	"source_kind", "schedule_header", "run_revision_before", "participant_snapshot_ids",
]
const _RECOVERY_PAYLOAD_KEYS_ACTION_ADMISSION_READY: Array[String] = [
	"schema_version", "source_kind", "payload_phase", "action_candidate", "action_candidate_sha256",
	"condition_candidate", "condition_candidate_sha256", "board_candidate", "board_candidate_sha256",
	"schedule_view_before", "schedule_view_before_sha256", "schedule_view_after", "schedule_view_after_sha256",
	"consequence_candidate", "consequence_candidate_sha256", "publication_plan", "publication_plan_sha256",
	"causal_sequence_reservation_request", "causal_sequence_reservation_candidate",
	"destination_intent", "notification_intent",
]

static func _recovery_payload_digest(source_kind: StringName, payload: Dictionary) -> Dictionary:
	if not SOURCE_KINDS.has(String(source_kind)):
		return _fail(&"consequence_source_kind_invalid", String(source_kind), {})
	var is_admission_ready := String(source_kind) in ACTION_SOURCE_KINDS \
		and typeof(payload.get("payload_phase")) == TYPE_STRING and str(payload.get("payload_phase")) == "admission_ready"
	var expected_keys: Array
	if is_admission_ready:
		expected_keys = _RECOVERY_PAYLOAD_KEYS_ACTION_ADMISSION_READY
	elif String(source_kind) == "schedule_done":
		expected_keys = _RECOVERY_PAYLOAD_KEYS_SCHEDULE
	else:
		expected_keys = _RECOVERY_PAYLOAD_KEYS_ACTION
	var shape := _exact_keys(payload, expected_keys, &"recovery_payload_member_set_invalid")
	if not shape.get("ok", false):
		return shape
	if str(payload["source_kind"]) != String(source_kind):
		return _fail(&"recovery_payload_source_kind_mismatch", str(payload["source_kind"]), {})
	if is_admission_ready:
		if typeof(payload["schema_version"]) != TYPE_INT or int(payload["schema_version"]) != 1:
			return _fail(&"recovery_payload_field_invalid", "schema_version must be exactly 1", {})
	else:
		if typeof(payload["run_revision_before"]) != TYPE_INT or int(payload["run_revision_before"]) < 0:
			return _fail(&"recovery_payload_field_invalid", "run_revision_before must be a nonnegative integer", {})
		if typeof(payload["participant_snapshot_ids"]) != TYPE_DICTIONARY:
			return _fail(&"recovery_payload_field_invalid", "participant_snapshot_ids must be an object", {})
		if String(source_kind) == "schedule_done":
			if typeof(payload["schedule_header"]) != TYPE_DICTIONARY:
				return _fail(&"recovery_payload_field_invalid", "schedule_header must be an object", {})
		else:
			if typeof(payload["action_receipt"]) != TYPE_DICTIONARY:
				return _fail(&"recovery_payload_field_invalid", "action_receipt must be an object", {})
	var digest := _canonical_sha256(payload)
	if digest.is_empty(): return _fail(&"recovery_payload_hash_invalid", "payload must be canonicalizable", {})
	return {"ok": true, "value": digest}


static func checkpoint_content_preimage(checkpoint_header: Dictionary, stage_candidate: Dictionary,
		proven_recovery_payload_sha256: String = "") -> Dictionary:
	var header_keys: Array = checkpoint_header.keys()
	header_keys.sort()
	var expected_header_keys: Array = [
		"kind", "operation_ordinal", "run_id", "source_ids", "stage", "transaction_id",
	]
	if header_keys != expected_header_keys:
		return _fail(&"checkpoint_header_invalid", "unexpected header keys: " + str(header_keys), {})
	if typeof(checkpoint_header["source_ids"]) != TYPE_ARRAY:
		return _fail(&"checkpoint_header_invalid", "source_ids must be an array", {})
	var normalized_header := checkpoint_header.duplicate(true)
	(normalized_header["source_ids"] as Array).sort()

	var candidate_validation := check_state(stage_candidate, true, proven_recovery_payload_sha256)
	if not candidate_validation.get("ok", false):
		return candidate_validation
	var candidate := stage_candidate.duplicate(true)
	if candidate["pending"] == null:
		return {"ok": true, "code": &"ok", "value": {"preimage": {
			"header": normalized_header,
			"stage_candidate": candidate,
		}}, "receipt": {}}
	var pending: Dictionary = candidate["pending"]
	pending["checkpoint_receipt"] = null
	var is_admission_preimage := str(pending["stage"]) == String(STAGE_SEQUENCE_COMMITTED) \
		and pending["admission_checkpoint_receipt"] == null
	if is_admission_preimage:
		pending.erase("admission_checkpoint_receipt")
	return {"ok": true, "code": &"ok", "value": {"preimage": {
		"header": normalized_header,
		"stage_candidate": candidate,
	}}, "receipt": {}}



func prepare_sequence_reservation(request: Dictionary, causal_sequence_receipt: Dictionary) -> Dictionary:
	if _pending == null:
		return _fail(&"consequence_no_pending_transaction", "prepare_sequence_reservation requires a pending transaction", {})
	var pending: Dictionary = _pending
	if str(pending["stage"]) not in [String(STAGE_ACTION_PREPARED), String(STAGE_PREPARED_CHECKPOINTED)]:
		return _fail(&"consequence_stage_invalid",
			"prepare_sequence_reservation requires a pre-admission stage", {"stage": pending["stage"]})
	if str(request.get("transaction_id", "")) != str(pending["transaction_id"]):
		return _fail(&"consequence_transaction_mismatch", "request.transaction_id must match the pending transaction", {})
	if str(request.get("source_kind", "")) != str(pending["source_kind"]):
		return _fail(&"consequence_source_kind_mismatch", "request.source_kind must match the pending transaction", {})
	var receipt_check := _validate_causal_sequence_receipt(causal_sequence_receipt, request, pending)
	if not receipt_check.get("ok", false):
		return receipt_check
	var state_after := _state_fields()
	state_after.pending = pending.duplicate()
	state_after.pending.stage = STAGE_SEQUENCE_COMMITTED
	state_after["run_revision"] = int(causal_sequence_receipt["run_revision"])
	state_after["causal_sequence"] = int(causal_sequence_receipt["causal_sequence"])
	return {"ok": true, "code": &"ok", "value": {"candidate": {
		"kind": &"sequence_reservation", "pre_run_revision": _run_revision, "state_after": state_after,
		"transaction_id": str(pending["transaction_id"]),
		"request_fingerprint": _canonical_sha256({"request": request, "causal_sequence_receipt": causal_sequence_receipt}),
	}}, "receipt": {}}


func prepare_action_handoff(action_receipt: Dictionary, expected_run_revision: int,
		recovery_payload: Dictionary) -> Dictionary:
	if _pending != null:
		return _fail(&"consequence_transaction_already_pending", "a pending transaction already exists", {})
	if int(expected_run_revision) != _run_revision:
		return _fail(&"stale_run_revision", "expected_run_revision no longer matches live run_revision",
			{"expected": expected_run_revision, "live": _run_revision})
	if typeof(action_receipt) != TYPE_DICTIONARY or action_receipt.is_empty():
		return _fail(&"consequence_field_invalid", "action_receipt must be a nonempty object", {})
	var source_kind := str(action_receipt.get("source_kind", ""))
	if source_kind not in ACTION_SOURCE_KINDS:
		return _fail(&"consequence_source_kind_invalid", source_kind, {})
	for required in ["transaction_id", "transaction_issuer_receipt", "source_commit_receipt_id",
			"source_commit_receipt_provenance"]:
		if not action_receipt.has(required):
			return _fail(&"consequence_field_invalid", "action_receipt missing " + required, {})
	if not action_receipt.transaction_issuer_receipt is Dictionary or not action_receipt.source_commit_receipt_provenance is Dictionary:
		return _fail(&"consequence_field_invalid", "action receipt proofs must be objects", {})
	var payload_check := _recovery_payload_digest(StringName(source_kind), recovery_payload)
	if not payload_check.get("ok", false):
		return payload_check
	var pending_after := {
		"source_kind": source_kind,
		"stage": STAGE_ACTION_PREPARED,
		"transaction_id": str(action_receipt["transaction_id"]),
		"transaction_issuer_receipt": action_receipt["transaction_issuer_receipt"],
		"source_commit_receipt_id": str(action_receipt["source_commit_receipt_id"]),
		"source_commit_receipt_provenance": action_receipt["source_commit_receipt_provenance"],
		"recovery_payload": recovery_payload,
		"recovery_payload_sha256": payload_check.value,
		"participant_receipts": {},
		"publication_progress": null,
		"destination_intent": null,
		"notification_intent": null,
		"admission_checkpoint_receipt": null,
		"checkpoint_receipt": null,
		"expected_run_revision": int(expected_run_revision),
	}
	var state_after := _state_fields()
	state_after["pending"] = pending_after.duplicate(true)
	READ_ONLY.freeze(state_after)
	return {"ok": true, "code": &"ok", "value": {"candidate": {
		"kind": &"action_handoff", "pre_run_revision": _run_revision, "state_after": state_after,
		"transaction_id": str(action_receipt["transaction_id"]),
		"request_fingerprint": _canonical_sha256({
			"action_receipt": action_receipt, "expected_run_revision": expected_run_revision,
			"recovery_payload": recovery_payload,
		}),
	}}, "receipt": {}}


func prepare_recovery_advance(transaction_id: String, expected_stage: StringName, next_stage: Variant,
		participant_receipts: Dictionary, destination_intent: Variant, notification_intent: Variant,
		publication_progress: Variant) -> Dictionary:
	if _pending == null:
		return _fail(&"consequence_no_pending_transaction", "prepare_recovery_advance requires a pending transaction", {})
	var pending: Dictionary = _pending
	if str(pending["transaction_id"]) != transaction_id:
		return _fail(&"consequence_transaction_mismatch", "transaction_id does not match the pending transaction", {})
	if str(pending["stage"]) != String(expected_stage):
		return _fail(&"consequence_stage_mismatch",
			"expected_stage does not match the live pending stage", {"live": pending["stage"], "expected": String(expected_stage)})
	if pending["admission_checkpoint_receipt"] == null:
		return _fail(&"consequence_admission_receipt_required",
			"prepare_recovery_advance requires an already-admitted pending transaction", {})
	if next_stage != null and typeof(next_stage) != TYPE_STRING and not (next_stage is StringName):
		return _fail(&"consequence_next_stage_invalid", "next_stage must be a StringName or null", {})

	var state_after := _state_fields()
	var pending_after := pending.duplicate()
	state_after.pending = pending_after
	var updated := {"participant_receipts": participant_receipts}
	if destination_intent != null: updated["destination_intent"] = destination_intent
	if notification_intent != null: updated["notification_intent"] = notification_intent

	if String(expected_stage) == String(STAGE_SEQUENCE_COMMITTED) and String(next_stage) == String(STAGE_PUBLICATION_PENDING):
		pending_after["stage"] = STAGE_PUBLICATION_PENDING
		updated["publication_progress"] = _validate_publication_progress_shape(publication_progress)
		if updated["publication_progress"] == null:
			return _fail(&"consequence_publication_progress_invalid", "publication_progress is required at this edge", {})
		var plan_hash_check := _check_publication_plan_hash(pending, updated["publication_progress"])
		if not plan_hash_check.get("ok", false):
			return plan_hash_check
	elif String(expected_stage) == String(STAGE_PUBLICATION_PENDING) and next_stage != null \
			and String(next_stage) == String(STAGE_PUBLICATION_PENDING):
		var progress_check: Variant = _validate_publication_progress_shape(publication_progress)
		if progress_check == null:
			return _fail(&"consequence_publication_progress_invalid", "publication_progress is required for callback progress", {})
		var plan_hash_check2 := _check_publication_plan_hash(pending, progress_check)
		if not plan_hash_check2.get("ok", false):
			return plan_hash_check2
		updated["publication_progress"] = progress_check
	elif String(expected_stage) == String(STAGE_PUBLICATION_PENDING) and next_stage == null:
		var complete_progress: Variant = pending["publication_progress"]
		if typeof(complete_progress) != TYPE_DICTIONARY:
			return _fail(&"consequence_publication_cursor_incomplete",
				"terminal cleanup requires a complete publication cursor", {})
		var complete_dict: Dictionary = complete_progress
		var is_complete: bool = int(complete_dict["next_callback_index"]) >= (complete_dict["callback_ids"] as Array).size()
		if not is_complete:
			return _fail(&"consequence_publication_cursor_incomplete",
				"terminal cleanup requires a complete publication cursor", {})
		state_after.outbox = _outbox.duplicate()
		var retained := _retain_pending_intents(pending, state_after.outbox)
		if not retained.get("ok", false):
			return retained
		state_after["pending"] = null
	else:
		return _fail(&"consequence_advance_edge_invalid",
			"no legal edge from %s with next_stage %s" % [String(expected_stage), str(next_stage)], {})

	if state_after.pending != null: pending_after.merge(updated.duplicate(true), true)
	READ_ONLY.freeze(state_after)
	return {"ok": true, "code": &"ok", "value": {
		"checkpoint_header": {
			"kind": &"consequence_cleanup" if next_stage == null else &"consequence_advance", "transaction_id": transaction_id,
			"stage": String(pending_after["stage"]),
			"operation_ordinal": 12 if next_stage == null else _operation_ordinal(
				str(pending["source_kind"]), expected_stage, next_stage, publication_progress),
			"run_id": "",
			"source_ids": [transaction_id],
		},
		"proven_recovery_payload_sha256": _proven_pending_payload_sha256,
		"stage_candidate": state_after,
	}, "receipt": {}}


static func _operation_ordinal(source_kind: String, expected_stage: StringName, next_stage: Variant,
		publication_progress: Variant) -> int:
	var is_action := source_kind in ACTION_SOURCE_KINDS
	if String(expected_stage) == String(STAGE_SEQUENCE_COMMITTED) and String(next_stage) == String(STAGE_PUBLICATION_PENDING):
		return 8 if is_action else 6
	if String(expected_stage) == String(STAGE_PUBLICATION_PENDING) and next_stage != null \
			and String(next_stage) == String(STAGE_PUBLICATION_PENDING):
		var progress: Dictionary = publication_progress as Dictionary
		var base := 9 if is_action else 7
		return base + int(progress.get("next_callback_index", 1)) - 1
	return 0


static func _check_publication_plan_hash(pending: Dictionary, progress: Dictionary) -> Dictionary:
	var recovery_payload: Dictionary = pending.get("recovery_payload", {})
	var expected: Variant = recovery_payload.get("publication_plan_sha256")
	if typeof(expected) != TYPE_STRING:
		return {"ok": true}
	if str(expected) != str(progress.get("publication_plan_sha256", "")):
		return _fail(&"consequence_publication_plan_hash_mismatch",
			"publication_progress.publication_plan_sha256 does not match the admitted publication_plan_sha256", {})
	return {"ok": true}


const CHECKPOINT_ORDINAL_STAGE_LAW: Dictionary = {
	0: "action_prepared", 1: "action_prepared", 2: "sequence_committed",
	8: "publication_pending", 9: "publication_pending", 10: "publication_pending",
	11: "publication_pending", 12: "publication_pending",
}


static func validate_checkpoint_ordinal_stage(operation_ordinal: int, stage: String) -> Dictionary:
	var expected: Variant = CHECKPOINT_ORDINAL_STAGE_LAW.get(operation_ordinal)
	if expected == null or stage != String(expected):
		return _fail(&"consequence_checkpoint_ordinal_stage_invalid",
			"operation_ordinal %d must pair with stage %s" % [operation_ordinal, str(expected)],
			{"operation_ordinal": operation_ordinal, "stage": stage})
	return {"ok": true}


func prepare_outbox_publication(request: Dictionary) -> Dictionary:
	if _pending != null:
		return _fail(&"consequence_publication_requires_no_pending", "prepare_outbox_publication requires no pending transaction", {})
	var keys: Array = request.keys()
	keys.sort()
	if keys != ["consumer", "key", "kind", "payload_hash", "provenance"]:
		return _fail(&"outbox_request_invalid", "unexpected request keys: " + str(keys), {})
	var kind := str(request["kind"])
	if kind not in OUTBOX_KINDS:
		return _fail(&"outbox_kind_invalid", kind, {})
	var entry: Variant = _outbox.get(kind)
	if typeof(entry) != TYPE_DICTIONARY:
		return _fail(&"outbox_entry_absent", kind, {})
	var live_entry: Dictionary = entry
	if str(live_entry["key"]) != str(request["key"]):
		return _fail(&"outbox_key_mismatch", str(request["key"]), {})
	if str(live_entry["payload_hash"]) != str(request["payload_hash"]):
		return _fail(&"outbox_payload_hash_mismatch", str(request["payload_hash"]), {})
	if live_entry["provenance"] != request["provenance"]:
		return _fail(&"outbox_provenance_mismatch", "", {})
	if str(live_entry["consumer"]) != str(request["consumer"]):
		return _fail(&"outbox_consumer_mismatch", str(request["consumer"]), {})
	if str(live_entry["status"]) != "pending":
		return _fail(&"outbox_already_published", kind, {})
	var state_after := _state_fields()
	state_after.outbox = _outbox.duplicate()
	state_after.outbox[kind] = live_entry.merged({"status": "published"}, true)
	READ_ONLY.freeze(state_after)
	return {"ok": true, "code": &"ok", "value": {"candidate": {
		"kind": &"outbox_publication", "outbox_kind": kind, "state_after": state_after,
	}}, "receipt": {}}


func _retain_pending_intents(pending: Dictionary, outbox: Dictionary) -> Dictionary:
	var pairs := [
		{"slot": "hospital", "intent": pending.get("destination_intent")},
		{"slot": "notification", "intent": pending.get("notification_intent")},
	]
	for pair: Dictionary in pairs:
		var raw: Variant = pair["intent"]
		if raw == null:
			continue
		if typeof(raw) != TYPE_DICTIONARY:
			return _fail(&"outbox_intent_invalid", str(pair["slot"]), {})
		var built := _durable_outbox_record(str(pair["slot"]), raw as Dictionary, pending)
		if not built.get("ok", false):
			return built
		var record: Dictionary = built["value"]["record"]
		var occupied: Variant = outbox.get(str(pair["slot"]))
		if typeof(occupied) == TYPE_DICTIONARY and occupied != record \
				and str(occupied.get("status", "")) != "published":
			return _fail(&"outbox_slot_occupied", str(pair["slot"]), {})
		outbox[str(pair["slot"])] = record
	return {"ok": true}


func _durable_outbox_record(slot: String, intent: Dictionary, pending: Dictionary) -> Dictionary:
	var intent_id := str(intent.get("intent_id", ""))
	var provenance: Variant = intent.get("intent_id_provenance")
	if intent_id.strip_edges().is_empty() or typeof(provenance) != TYPE_DICTIONARY:
		return _fail(&"outbox_intent_invalid", slot, {})
	var recovery: Dictionary = pending.get("recovery_payload", {})
	var action_receipt: Variant = recovery.get("action_receipt")
	if typeof(action_receipt) != TYPE_DICTIONARY:
		for raw_recipe: Variant in (recovery.get("publication_plan", []) as Array):
			if typeof(raw_recipe) != TYPE_DICTIONARY:
				continue
			var recipe: Dictionary = raw_recipe
			if str(recipe.get("participant", "")) == "action_source" \
					and typeof(recipe.get("publication")) == TYPE_DICTIONARY:
				action_receipt = (recipe["publication"] as Dictionary).get("action_receipt")
				break
	if typeof(action_receipt) != TYPE_DICTIONARY:
		return _fail(&"outbox_action_receipt_missing", intent_id, {})
	var condition_receipt: Variant = recovery.get("condition_candidate")
	if typeof(condition_receipt) != TYPE_DICTIONARY:
		condition_receipt = {
			"receipt_id": str(intent.get("source_condition_receipt_id", "")),
			"receipt_provenance": intent.get("source_condition_receipt_provenance", {}) as Dictionary,
		}
	if str((condition_receipt as Dictionary).get("receipt_id", "")).strip_edges().is_empty():
		return _fail(&"outbox_condition_receipt_missing", intent_id, {})
	var consumer := "desktop_notification"
	if slot == "hospital":
		consumer = "condition_hospital" if str(intent.get("kind", "")) == "hospital_day" \
			else "day7_terminal"
	var record := {
		"action_receipt": action_receipt,
		"causal_sequence": _causal_sequence,
		"condition_receipt": condition_receipt,
		"consumer": consumer,
		"key": intent_id,
		"payload": intent,
		"payload_hash": _canonical_sha256(intent),
		"provenance": provenance,
		"status": "pending",
	}
	return {"ok": true, "code": &"ok", "value": {"record": record}, "receipt": {}}


func _validate_causal_sequence_receipt(receipt: Dictionary, request: Dictionary, pending: Dictionary) -> Dictionary:
	var expected_keys: Array = [
		"branch_id", "causal_day_instance", "causal_sequence", "desktop_timeline_generation",
		"receipt_id", "receipt_provenance", "run_id", "run_revision", "source_commit_receipt_id",
		"source_commit_receipt_provenance", "source_kind", "transaction_id", "transaction_issuer_receipt",
	]
	var shape := _exact_keys(receipt, expected_keys, &"causal_sequence_receipt_invalid")
	if not shape.get("ok", false):
		return shape
	if str(receipt["transaction_id"]) != str(pending["transaction_id"]):
		return _fail(&"causal_sequence_receipt_transaction_mismatch", "", {})
	if str(receipt["source_kind"]) != str(pending["source_kind"]):
		return _fail(&"causal_sequence_receipt_source_kind_mismatch", "", {})
	if str(receipt["causal_day_instance"]) != _causal_day_instance:
		return _fail(&"causal_sequence_receipt_causal_day_mismatch", "", {})
	if typeof(receipt["causal_sequence"]) != TYPE_INT or int(receipt["causal_sequence"]) != _causal_sequence + 1:
		return _fail(&"causal_sequence_conflict", "causal_sequence must be exactly one past the live value", {})
	if typeof(receipt["run_revision"]) != TYPE_INT or int(receipt["run_revision"]) != _run_revision + 1:
		return _fail(&"causal_sequence_conflict", "run_revision must be exactly one past the live value", {})
	return {"ok": true}


func _validate_publication_progress_shape(progress: Variant) -> Variant:
	if typeof(progress) != TYPE_DICTIONARY:
		return null
	var value: Dictionary = progress
	var keys: Array = value.keys()
	keys.sort()
	if keys != ["callback_ids", "callback_receipts", "next_callback_index", "publication_plan_sha256"]:
		return null
	if typeof(value["publication_plan_sha256"]) != TYPE_STRING or not _is_lowercase_sha256(str(value["publication_plan_sha256"])):
		return null
	if typeof(value["callback_ids"]) != TYPE_ARRAY:
		return null
	for callback_id: Variant in (value["callback_ids"] as Array):
		if typeof(callback_id) != TYPE_STRING:
			return null
	if typeof(value["next_callback_index"]) != TYPE_INT or int(value["next_callback_index"]) < 0 \
			or int(value["next_callback_index"]) > (value["callback_ids"] as Array).size():
		return null
	if typeof(value["callback_receipts"]) != TYPE_DICTIONARY:
		return null
	return value

static func validate(state: Dictionary, proven: String = "") -> Dictionary:
	var checked := check_state(state, false, proven)
	if not checked.ok: return checked
	return {"ok": true, "value": {"state": state}}
