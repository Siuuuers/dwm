class_name DesktopConsequenceState
extends RefCounted

const READ_ONLY := preload("res://scripts/domain/ReadOnlyData.gd")


const _CANONICAL_JSON := preload("res://scripts/validation/CanonicalJsonWriter.gd")

const SOURCE_KINDS: Array[String] = ["minesweeper_round", "shop_purchase", "schedule_done"]
const ACTION_SOURCE_KINDS: Array[String] = ["minesweeper_round", "shop_purchase"]

const STAGE_ACTION_PREPARED := &"action_prepared"
const STAGE_PREPARED_CHECKPOINTED := &"prepared_checkpointed"
const STAGE_SEQUENCE_COMMITTED := &"sequence_committed"
const STAGE_PUBLICATION_PENDING := &"publication_pending"

const OUTBOX_KINDS: Array[String] = ["notification", "hospital"]

const _STATE_KEYS: Array[String] = [
	"schema_version", "run_revision", "causal_sequence", "causal_day_instance",
	"causal_day_instance_issuer_receipt", "pending", "outbox", "shop_ledger",
]
const _ISSUER_PROVENANCE_KEYS: Array[String] = ["causal_day_instance", "causal_day_instance_issuer_receipt"]
const _ISSUER_RECEIPT_KEYS: Array[String] = ["counter", "namespace", "numeric_value", "purpose", "receipt_id", "token"]

const _SHOP_LEDGER_KEYS: Array[String] = [
	"supportz_branch_purchase_count", "supportz_last_purchase_causal_day_instance",
	"base_completion_receipts",
]
const _BASE_COMPLETION_RECEIPT_KEYS: Array[String] = ["kind", "app_round_ordinal", "causal_day_instance"]
const _BASE_COMPLETION_ORDINALS := [1, 2]

const _PENDING_KEYS: Array[String] = [
	"source_kind", "stage", "transaction_id", "transaction_issuer_receipt", "source_commit_receipt_id",
	"source_commit_receipt_provenance", "recovery_payload", "recovery_payload_sha256",
	"participant_receipts", "publication_progress", "destination_intent", "notification_intent",
	"admission_checkpoint_receipt", "checkpoint_receipt", "expected_run_revision",
]

const _OUTBOX_ENTRY_KEYS_LEGACY: Array[String] = ["consumer", "key", "payload_hash", "provenance", "status"]
const _OUTBOX_ENTRY_KEYS: Array[String] = [
	"action_receipt", "causal_sequence", "condition_receipt", "consumer", "key", "payload",
	"payload_hash", "provenance", "status",
]
const _OUTBOX_STATUSES: Array[String] = ["pending", "published"]

var _run_revision: int = 0
var _causal_sequence: int = 0
var _causal_day_instance: String = ""
var _causal_day_instance_issuer_receipt: Dictionary = {}
var _pending: Variant = null
var _outbox: Dictionary = {}
var _command_receipts: Dictionary = {}
var _shop_ledger: Dictionary = _empty_shop_ledger()
var _proven_pending_payload_sha256: String = ""
var _current_state: Dictionary = {}


static func _empty_shop_ledger() -> Dictionary:
	return {
		"supportz_branch_purchase_count": 0, "supportz_last_purchase_causal_day_instance": "",
		"base_completion_receipts": [],
	}



static func make_empty(issuer_provenance: Dictionary) -> Dictionary:
	var provenance_check := _validate_issuer_provenance(issuer_provenance)
	if not provenance_check.get("ok", false):
		return provenance_check
	var state := {
		"schema_version": 1,
		"run_revision": 0,
		"causal_sequence": 0,
		"causal_day_instance": str(issuer_provenance["causal_day_instance"]),
		"causal_day_instance_issuer_receipt": (issuer_provenance["causal_day_instance_issuer_receipt"] as Dictionary).duplicate(),
		"pending": null,
		"outbox": {},
		"shop_ledger": _empty_shop_ledger(),
	}
	return {"ok": true, "code": &"ok", "value": {"state": state}, "receipt": {}}


static func check_state(state: Dictionary, allow_pending_admission: bool = false,
		proven_recovery_payload_sha256: String = "") -> Dictionary:
	var shape := _exact_keys(state, _STATE_KEYS, &"consequence_member_set_invalid")
	if not shape.get("ok", false):
		return shape
	if typeof(state["schema_version"]) != TYPE_INT or int(state["schema_version"]) != 1:
		return _fail(&"consequence_field_invalid", "schema_version must be exactly 1", {"field": "schema_version"})
	if typeof(state["run_revision"]) != TYPE_INT or int(state["run_revision"]) < 0:
		return _fail(&"consequence_field_invalid", "run_revision must be a nonnegative integer", {"field": "run_revision"})
	if typeof(state["causal_sequence"]) != TYPE_INT or int(state["causal_sequence"]) < 0:
		return _fail(&"consequence_field_invalid", "causal_sequence must be a nonnegative integer", {"field": "causal_sequence"})
	var provenance_check := _validate_issuer_provenance({
		"causal_day_instance": state["causal_day_instance"],
		"causal_day_instance_issuer_receipt": state["causal_day_instance_issuer_receipt"],
	})
	if not provenance_check.get("ok", false):
		return provenance_check
	if state["pending"] != null:
		if typeof(state["pending"]) != TYPE_DICTIONARY:
			return _fail(&"consequence_field_invalid", "pending must be null or an object", {"field": "pending"})
		var pending_check := _validate_pending(state["pending"] as Dictionary, allow_pending_admission,
			proven_recovery_payload_sha256)
		if not pending_check.get("ok", false):
			return pending_check
	var outbox_check := _validate_outbox(state["outbox"])
	if not outbox_check.get("ok", false):
		return outbox_check
	var shop_ledger_check := _validate_shop_ledger(state["shop_ledger"])
	if not shop_ledger_check.get("ok", false):
		return shop_ledger_check
	return {"ok": true}


func capture() -> Dictionary:
	if _current_state.is_empty():
		_current_state = _state_fields()
		READ_ONLY.freeze(_current_state)
	return _capture_result(_current_state)


func prepare_restore(state: Dictionary, proven_recovery_payload_sha256: String = "") -> Dictionary:
	var checked := check_state(state, false, proven_recovery_payload_sha256)
	if not checked.ok: return checked
	# SaveManager publishes frozen loads; new-day preparation transfers its new state here.
	READ_ONLY.freeze(state, true)
	return {"ok": true, "code": &"ok", "value": {"candidate": {
		"kind": &"restore", "state_after": state,
		"proven_recovery_payload_sha256": proven_recovery_payload_sha256,
	}}, "receipt": {}}


func prepare_record_base_completion(receipt: Dictionary) -> Dictionary:
	var receipt_check := _validate_base_completion_receipt(receipt)
	if not receipt_check.get("ok", false):
		return receipt_check
	var normalized := {
		"kind": "complete", "app_round_ordinal": int(receipt["app_round_ordinal"]),
		"causal_day_instance": str(receipt["causal_day_instance"]),
	}
	var state_after := _state_fields()
	state_after.shop_ledger = _shop_ledger.duplicate()
	var existing: Array = _shop_ledger.base_completion_receipts.duplicate()
	state_after.shop_ledger.base_completion_receipts = existing
	if not existing.has(normalized):
		existing.append(normalized)
	READ_ONLY.freeze(state_after)
	return {"ok": true, "code": &"ok", "value": {"candidate": {
		"kind": &"shop_ledger_base_completion", "state_after": state_after,
	}}, "receipt": {}}


func prepare_record_supportz_purchase(transaction_id: String, causal_day_instance: String) -> Dictionary:
	if transaction_id.strip_edges().is_empty():
		return _fail(&"invalid_transaction_id", "transaction_id must be nonblank", {})
	if causal_day_instance.strip_edges().is_empty():
		return _fail(&"invalid_causal_day_instance", "causal_day_instance must be nonblank", {})
	var state_after := _state_fields()
	var ledger := _shop_ledger.duplicate()
	state_after.shop_ledger = ledger
	ledger["supportz_branch_purchase_count"] = int(ledger["supportz_branch_purchase_count"]) + 1
	ledger["supportz_last_purchase_causal_day_instance"] = causal_day_instance
	READ_ONLY.freeze(state_after)
	return {"ok": true, "code": &"ok", "value": {"candidate": {
		"kind": &"shop_ledger_supportz_purchase", "state_after": state_after,
		"transaction_id": transaction_id,
		"request_fingerprint": _canonical_sha256({"causal_day_instance": causal_day_instance}),
	}}, "receipt": {}}


func supportz_eligibility_state(causal_day_instance: String) -> Dictionary:
	if causal_day_instance.strip_edges().is_empty():
		return _fail(&"invalid_causal_day_instance", "causal_day_instance must be nonblank", {})
	var projected: Array = []
	for entry: Variant in (_shop_ledger["base_completion_receipts"] as Array):
		var record: Dictionary = entry
		projected.append({
			"kind": str(record["kind"]), "app_round_ordinal": int(record["app_round_ordinal"]),
			"causal_day_instance": str(record["causal_day_instance"]),
		})
	return {"ok": true, "code": &"ok", "value": {"state": {
		"causal_day_instance": causal_day_instance,
		"completion_receipts": projected,
		"branch_purchase_count": int(_shop_ledger["supportz_branch_purchase_count"]),
		"daily_purchase_done": str(_shop_ledger["supportz_last_purchase_causal_day_instance"]) == causal_day_instance,
	}}, "receipt": {}}



func commit(candidate: Dictionary) -> Dictionary:
	if not candidate.has("kind") or not (candidate["kind"] is StringName):
		return _fail(&"invalid_candidate", "candidate.kind is required", {})
	var kind: StringName = candidate["kind"]
	if kind == &"restore":
		if typeof(candidate.get("state_after")) != TYPE_DICTIONARY:
			return _fail(&"invalid_candidate", "restore candidate.state_after is required", {})
		_adopt_state(candidate["state_after"], str(candidate.get("proven_recovery_payload_sha256", "")))
		return capture()
	if typeof(candidate.get("state_after")) != TYPE_DICTIONARY:
		return _fail(&"invalid_candidate", "candidate.state_after is required", {})

	var ledger_key := _ledger_key(candidate)
	if not ledger_key.is_empty():
		var request_fingerprint := str(candidate.get("request_fingerprint", ""))
		if _command_receipts.has(ledger_key):
			var recorded: Dictionary = _command_receipts[ledger_key]
			if str(recorded["request_fingerprint"]) == request_fingerprint:
				return _capture_result(recorded.state)
			return _fail(&"consequence_command_conflict",
				"this transaction's operation was already committed with different bytes", {"key": ledger_key})

	if candidate.has("pre_run_revision") and int(candidate["pre_run_revision"]) != _run_revision:
		return _fail(&"stale_run_revision",
			"the candidate was prepared against a different run_revision than the current one",
			{"expected": _run_revision, "candidate_pre_run_revision": candidate["pre_run_revision"]})
	_adopt_state(candidate["state_after"], str(candidate.get("proven_recovery_payload_sha256", "")))
	var state := _current_state
	if not ledger_key.is_empty():
		# Adoption replaces the owned fields, so a retry can retain this revision.
		_command_receipts[ledger_key] = {
			"request_fingerprint": str(candidate.get("request_fingerprint", "")),
			"state": state,
		}
	return _capture_result(state)


static func _ledger_key(candidate: Dictionary) -> String:
	var transaction_id := str(candidate.get("transaction_id", ""))
	if transaction_id.is_empty():
		return ""
	return transaction_id + "@" + String(candidate["kind"])


func rollback(backup: Dictionary) -> Dictionary:
	if typeof(backup.get("state")) != TYPE_DICTIONARY:
		return _fail(&"invalid_backup", "backup.state is required", {})
	_adopt_state(backup["state"])
	_proven_pending_payload_sha256 = ""
	return {"ok": true, "code": &"ok", "value": {"restored": true}, "receipt": {}}


func _adopt_state(state: Dictionary, proven_recovery_payload_sha256: String = "") -> void:
	READ_ONLY.freeze(state, true)
	_current_state = state
	_run_revision = int(state["run_revision"])
	_causal_sequence = int(state["causal_sequence"])
	_causal_day_instance = str(state["causal_day_instance"])
	_causal_day_instance_issuer_receipt = state.causal_day_instance_issuer_receipt
	_pending = state.pending
	_outbox = state.outbox
	_shop_ledger = state.shop_ledger
	if _pending == null:
		_proven_pending_payload_sha256 = ""
	elif not proven_recovery_payload_sha256.is_empty():
		_proven_pending_payload_sha256 = proven_recovery_payload_sha256
	elif str((_pending as Dictionary).get("recovery_payload_sha256", "")) != _proven_pending_payload_sha256:
		_proven_pending_payload_sha256 = ""



func _state_fields() -> Dictionary:
	return {
		"schema_version": 1, "run_revision": _run_revision, "causal_sequence": _causal_sequence,
		"causal_day_instance": _causal_day_instance,
		"causal_day_instance_issuer_receipt": _causal_day_instance_issuer_receipt,
		"pending": _pending, "outbox": _outbox, "shop_ledger": _shop_ledger,
	}


static func _capture_result(state: Dictionary) -> Dictionary:
	return {"ok": true, "code": &"ok", "value": {"state": state}, "receipt": {}}


static func _validate_issuer_provenance(provenance: Dictionary) -> Dictionary:
	var shape := _exact_keys(provenance, _ISSUER_PROVENANCE_KEYS, &"issuer_provenance_invalid")
	if not shape.get("ok", false):
		return shape
	if typeof(provenance["causal_day_instance"]) != TYPE_STRING \
			or str(provenance["causal_day_instance"]).strip_edges().is_empty():
		return _fail(&"issuer_provenance_invalid", "causal_day_instance must be nonblank", {})
	if typeof(provenance["causal_day_instance_issuer_receipt"]) != TYPE_DICTIONARY:
		return _fail(&"issuer_provenance_invalid", "causal_day_instance_issuer_receipt must be an object", {})
	var receipt: Dictionary = provenance["causal_day_instance_issuer_receipt"]
	var receipt_shape := _exact_keys(receipt, _ISSUER_RECEIPT_KEYS, &"issuer_provenance_invalid")
	if not receipt_shape.get("ok", false):
		return receipt_shape
	if str(receipt["purpose"]) != "causal_day_instance":
		return _fail(&"issuer_provenance_wrong_purpose", str(receipt["purpose"]), {})
	if str(receipt["token"]) != str(provenance["causal_day_instance"]):
		return _fail(&"issuer_provenance_token_mismatch", "", {})
	return {"ok": true}


static func _validate_pending(pending: Dictionary, allow_pending_admission: bool,
		proven_recovery_payload_sha256: String = "") -> Dictionary:
	var shape := _exact_keys(pending, _PENDING_KEYS, &"pending_member_set_invalid")
	if not shape.get("ok", false):
		return shape
	if str(pending["source_kind"]) not in SOURCE_KINDS:
		return _fail(&"consequence_source_kind_invalid", str(pending["source_kind"]), {})
	if not (pending["stage"] is StringName) and typeof(pending["stage"]) != TYPE_STRING:
		return _fail(&"pending_field_invalid", "stage must be a StringName", {})
	if String(pending["stage"]) not in ["action_prepared", "prepared_checkpointed", "sequence_committed", "publication_pending"]:
		return _fail(&"pending_stage_invalid", String(pending["stage"]), {})
	if typeof(pending["transaction_id"]) != TYPE_STRING or str(pending["transaction_id"]).strip_edges().is_empty():
		return _fail(&"pending_field_invalid", "transaction_id must be nonblank", {})
	if typeof(pending["transaction_issuer_receipt"]) != TYPE_DICTIONARY:
		return _fail(&"pending_field_invalid", "transaction_issuer_receipt must be an object", {})
	if typeof(pending["source_commit_receipt_id"]) != TYPE_STRING or str(pending["source_commit_receipt_id"]).strip_edges().is_empty():
		return _fail(&"pending_field_invalid", "source_commit_receipt_id must be nonblank", {})
	if typeof(pending["source_commit_receipt_provenance"]) != TYPE_DICTIONARY:
		return _fail(&"pending_field_invalid", "source_commit_receipt_provenance must be an object", {})
	if typeof(pending["recovery_payload"]) != TYPE_DICTIONARY:
		return _fail(&"pending_field_invalid", "recovery_payload must be an object", {})
	if not _is_lowercase_sha256(pending["recovery_payload_sha256"]):
		return _fail(&"pending_field_invalid", "recovery_payload_sha256 must be lowercase sha256 hex", {})
	if proven_recovery_payload_sha256.is_empty() \
			or proven_recovery_payload_sha256 != str(pending["recovery_payload_sha256"]):
		if _canonical_sha256(pending["recovery_payload"]) != str(pending["recovery_payload_sha256"]):
			return _fail(&"pending_recovery_payload_hash_mismatch", "", {})
	if typeof(pending["participant_receipts"]) != TYPE_DICTIONARY:
		return _fail(&"pending_field_invalid", "participant_receipts must be an object", {})
	var stage_string := String(pending["stage"])
	var pre_admission := stage_string in ["action_prepared", "prepared_checkpointed"]
	if pre_admission:
		if pending["admission_checkpoint_receipt"] != null:
			return _fail(&"pending_admission_receipt_forbidden",
				"admission_checkpoint_receipt must be null before sequence_committed", {})
		if pending["checkpoint_receipt"] != null:
			return _fail(&"pending_checkpoint_receipt_forbidden",
				"checkpoint_receipt must be null before admission", {})
	else:
		var is_in_flight_admission := allow_pending_admission and stage_string == "sequence_committed" \
			and pending["admission_checkpoint_receipt"] == null and pending["checkpoint_receipt"] == null
		if not is_in_flight_admission:
			if typeof(pending["admission_checkpoint_receipt"]) != TYPE_DICTIONARY:
				return _fail(&"pending_admission_receipt_required",
					"admission_checkpoint_receipt must be set once admitted", {})
			if typeof(pending["checkpoint_receipt"]) != TYPE_DICTIONARY:
				return _fail(&"pending_checkpoint_receipt_required", "checkpoint_receipt must be set once admitted", {})
	if stage_string == "publication_pending":
		if typeof(pending["publication_progress"]) != TYPE_DICTIONARY:
			return _fail(&"pending_publication_progress_required",
				"publication_progress must be set while publication_pending", {})
	else:
		if pending["publication_progress"] != null:
			return _fail(&"pending_publication_progress_forbidden",
				"publication_progress must be null outside publication_pending", {})
	if typeof(pending["expected_run_revision"]) != TYPE_INT or int(pending["expected_run_revision"]) < 0:
		return _fail(&"pending_field_invalid", "expected_run_revision must be a nonnegative integer", {})
	return {"ok": true}


static func _validate_outbox(outbox: Variant) -> Dictionary:
	if typeof(outbox) != TYPE_DICTIONARY:
		return _fail(&"outbox_invalid", "outbox must be an object", {})
	var value: Dictionary = outbox
	for key: Variant in value:
		if typeof(key) != TYPE_STRING or str(key) not in OUTBOX_KINDS:
			return _fail(&"outbox_kind_invalid", str(key), {})
		if typeof(value[key]) != TYPE_DICTIONARY:
			return _fail(&"outbox_entry_invalid", str(key), {})
		var entry: Dictionary = value[key]
		var keys: Array = entry.keys()
		keys.sort()
		if keys != _OUTBOX_ENTRY_KEYS_LEGACY and keys != _OUTBOX_ENTRY_KEYS:
			return _fail(&"outbox_entry_member_set_invalid", "unexpected outbox entry members", {})
		if str(entry["status"]) not in _OUTBOX_STATUSES:
			return _fail(&"outbox_status_invalid", str(entry["status"]), {})
		if keys == _OUTBOX_ENTRY_KEYS:
			if typeof(entry["payload"]) != TYPE_DICTIONARY \
					or typeof(entry["action_receipt"]) != TYPE_DICTIONARY \
					or typeof(entry["condition_receipt"]) != TYPE_DICTIONARY \
					or typeof(entry["causal_sequence"]) != TYPE_INT:
				return _fail(&"outbox_entry_invalid", "a durable outbox record retains its causal payload and receipts", {})
			if str(entry["payload_hash"]) != _canonical_sha256(entry["payload"]):
				return _fail(&"outbox_payload_hash_mismatch", str(entry["key"]), {})
	return {"ok": true}


static func _validate_shop_ledger(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return _fail(&"shop_ledger_invalid", "shop_ledger must be an object", {})
	var shape := _exact_keys(value, _SHOP_LEDGER_KEYS, &"shop_ledger_member_set_invalid")
	if not shape.get("ok", false):
		return shape
	var ledger: Dictionary = value
	if typeof(ledger["supportz_branch_purchase_count"]) != TYPE_INT \
			or int(ledger["supportz_branch_purchase_count"]) < 0:
		return _fail(&"shop_ledger_field_invalid",
			"supportz_branch_purchase_count must be a nonnegative integer", {})
	if typeof(ledger["supportz_last_purchase_causal_day_instance"]) != TYPE_STRING:
		return _fail(&"shop_ledger_field_invalid",
			"supportz_last_purchase_causal_day_instance must be a string", {})
	if typeof(ledger["base_completion_receipts"]) != TYPE_ARRAY:
		return _fail(&"shop_ledger_field_invalid", "base_completion_receipts must be an array", {})
	for entry: Variant in (ledger["base_completion_receipts"] as Array):
		var receipt_check := _validate_base_completion_receipt(entry)
		if not receipt_check.get("ok", false):
			return receipt_check
	return {"ok": true}


static func _validate_base_completion_receipt(entry: Variant) -> Dictionary:
	if typeof(entry) != TYPE_DICTIONARY:
		return _fail(&"base_completion_receipt_invalid", "every base completion receipt must be an object", {})
	var shape := _exact_keys(entry, _BASE_COMPLETION_RECEIPT_KEYS, &"base_completion_receipt_invalid")
	if not shape.get("ok", false):
		return shape
	var receipt: Dictionary = entry
	if str(receipt["kind"]) != "complete":
		return _fail(&"base_completion_receipt_invalid", "kind must be complete", {})
	if typeof(receipt["app_round_ordinal"]) != TYPE_INT \
			or not _BASE_COMPLETION_ORDINALS.has(int(receipt["app_round_ordinal"])):
		return _fail(&"base_completion_receipt_invalid", "app_round_ordinal must be 1 or 2", {})
	if typeof(receipt["causal_day_instance"]) != TYPE_STRING \
			or str(receipt["causal_day_instance"]).strip_edges().is_empty():
		return _fail(&"base_completion_receipt_invalid", "causal_day_instance must be nonblank", {})
	return {"ok": true}


static func _exact_keys(value: Dictionary, expected: Array, code: StringName) -> Dictionary:
	if value.size() != expected.size():
		return _fail(code, "expected %d members, saw %d" % [expected.size(), value.size()], {"size": value.size()})
	for key: String in expected:
		if not value.has(key):
			return _fail(code, "missing member: %s" % key, {"missing": key})
	return {"ok": true}


static func _canonical_sha256(value: Variant) -> String:
	var emitted: Dictionary = _CANONICAL_JSON.stringify(value)
	if not emitted.get("ok", false):
		return ""
	return str(emitted["value"]).sha256_text()


static func _is_lowercase_sha256(value: Variant) -> bool:
	if typeof(value) != TYPE_STRING:
		return false
	var text := str(value)
	if text.length() != 64:
		return false
	for codepoint in text.to_utf8_buffer():
		if not (codepoint >= 48 and codepoint <= 57) and not (codepoint >= 97 and codepoint <= 102):
			return false
	return true


static func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}
