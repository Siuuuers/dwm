extends "res://scripts/domain/contact/ContactInvitationState.gd"

const GROUP_PAIR: Array[String] = ["priscilla", "lavinia"]
const GROUP_PAIR_KEY := "priscilla_lavinia"
const _SOURCE_RECEIPT_KEYS: Array[String] = [
	"action_id", "day", "kind", "participants", "previous_receipt_id",
	"receipt_id", "receipt_provenance",
]
const _SOURCE_PROVENANCE_KEYS: Array[String] = [
	"child_id", "child_kind", "ordinal", "parent_receipt_id", "schema_version", "source_ids",
]
static func get_schedule_source_receipt(state: Dictionary, receipt_id: String) -> Dictionary:
	if receipt_id.strip_edges().is_empty():
		return _fail(&"invalid_source_receipt_id", "receipt_id must be nonblank")
	var index: Variant = state.get("schedule_source_receipts")
	if typeof(index) != TYPE_DICTIONARY or not (index as Dictionary).has(receipt_id):
		return _fail(&"schedule_source_receipt_absent", receipt_id)
	var receipt: Variant = (index as Dictionary)[receipt_id]
	var shape := _validate_source_receipt_shape(receipt_id, receipt)
	if not shape.get("ok", false):
		return shape
	return {"ok": true, "code": &"ok", "value": {"receipt": (receipt as Dictionary).duplicate(true)}, "receipt": {}}

static func _project(path: String, value: Variant) -> Dictionary:
	var normalized: Variant = String(value) if typeof(value) == TYPE_STRING_NAME else value
	var emitted: Dictionary = _CANONICAL_WRITER.stringify(normalized)
	if not emitted.get("ok", false):
		return _fail(&"schedule_source_projection_invalid", path)
	return {"ok": true, "code": &"ok", "value": "%s=%s" % [path, str(emitted["value"])], "receipt": {}}

static func _validate_source_receipt_shape(receipt_id: String, value: Variant) -> Dictionary:
	if receipt_id.strip_edges().is_empty() or typeof(value) != TYPE_DICTIONARY:
		return _fail(&"schedule_source_receipt_malformed", receipt_id)
	var receipt: Dictionary = value
	if not _has_exact_keys(receipt, _SOURCE_RECEIPT_KEYS):
		return _fail(&"schedule_source_receipt_malformed", receipt_id)
	if typeof(receipt["receipt_id"]) != TYPE_STRING or receipt["receipt_id"] != receipt_id \
			or not _is_prefixed_digest(receipt_id, "contact_source."):
		return _fail(&"schedule_source_receipt_id_mismatch", receipt_id)
	if typeof(receipt["kind"]) != TYPE_STRING \
			or str(receipt["kind"]) not in ["solo_read_acceptance", "group_reply_acceptance"]:
		return _fail(&"schedule_source_receipt_kind_invalid", receipt_id)
	if typeof(receipt["action_id"]) != TYPE_STRING \
			or str(receipt["action_id"]).strip_edges().is_empty():
		return _fail(&"schedule_source_receipt_action_invalid", receipt_id)
	if typeof(receipt["day"]) != TYPE_INT or int(receipt["day"]) < 1 or int(receipt["day"]) > 7:
		return _fail(&"schedule_source_receipt_day_invalid", receipt_id)
	if typeof(receipt["participants"]) != TYPE_ARRAY:
		return _fail(&"schedule_source_receipt_participants_invalid", receipt_id)
	var participants: Array = receipt["participants"]
	for participant: Variant in participants:
		if typeof(participant) != TYPE_STRING or str(participant).strip_edges().is_empty():
			return _fail(&"schedule_source_receipt_participants_invalid", receipt_id)
	var kind := str(receipt["kind"])
	var day := int(receipt["day"])
	var action_id := str(receipt["action_id"])
	var role := "contact_source.solo"
	if kind == "solo_read_acceptance":
		if participants.size() != 1 or str(participants[0]) not in FRIEND_IDS \
				or action_id != "solo:%s:day%d" % [participants[0], day]:
			return _fail(&"schedule_source_receipt_action_mismatch", receipt_id)
	else:
		role = "contact_source.group"
		if participants != GROUP_PAIR \
				or action_id != "group:%s:day%d" % [GROUP_PAIR_KEY, day]:
			return _fail(&"schedule_source_receipt_action_mismatch", receipt_id)
	if typeof(receipt["previous_receipt_id"]) != TYPE_STRING \
			or str(receipt["previous_receipt_id"]).strip_edges().is_empty():
		return _fail(&"schedule_source_predecessor_invalid", receipt_id)

	var provenance_value: Variant = receipt["receipt_provenance"]
	if typeof(provenance_value) != TYPE_DICTIONARY \
			or not _has_exact_keys(provenance_value, _SOURCE_PROVENANCE_KEYS):
		return _fail(&"schedule_source_provenance_malformed", receipt_id)
	var provenance: Dictionary = provenance_value
	if typeof(provenance["schema_version"]) != TYPE_INT or provenance["schema_version"] != 1 \
			or typeof(provenance["parent_receipt_id"]) != TYPE_STRING \
			or not _is_prefixed_digest(str(provenance["parent_receipt_id"]), "issuer_receipt.") \
			or typeof(provenance["child_kind"]) != TYPE_STRING \
			or provenance["child_kind"] != "contact_source" \
			or typeof(provenance["ordinal"]) != TYPE_INT or provenance["ordinal"] != 0 \
			or typeof(provenance["child_id"]) != TYPE_STRING \
			or provenance["child_id"] != receipt_id:
		return _fail(&"schedule_source_provenance_mismatch", receipt_id)
	if typeof(provenance["source_ids"]) != TYPE_ARRAY:
		return _fail(&"schedule_source_projection_malformed", receipt_id)
	var source_ids: Array = provenance["source_ids"]
	if source_ids.size() != 7:
		return _fail(&"schedule_source_projection_mismatch", receipt_id)
	var previous_source := ""
	var command_source_count := 0
	for source_value: Variant in source_ids:
		if typeof(source_value) != TYPE_STRING or str(source_value).strip_edges().is_empty():
			return _fail(&"schedule_source_projection_malformed", receipt_id)
		var source := str(source_value)
		if not previous_source.is_empty() and source <= previous_source:
			return _fail(&"schedule_source_projection_unsorted", receipt_id)
		previous_source = source
		if source.begins_with("command_id="):
			if not _is_transaction_projection(source):
				return _fail(&"schedule_source_command_projection_invalid", receipt_id)
			command_source_count += 1
	if command_source_count != 1:
		return _fail(&"schedule_source_command_projection_invalid", receipt_id)
	for pair: Array in [
		["role", role], ["kind", kind], ["action_id", action_id], ["day", day],
		["participants", participants], ["previous_receipt_id", receipt["previous_receipt_id"]],
	]:
		var projected := _project(str(pair[0]), pair[1])
		if not projected.get("ok", false) or str(projected.get("value", "")) not in source_ids:
			return _fail(&"schedule_source_projection_mismatch", receipt_id)
	return {"ok": true, "code": &"ok", "value": {}, "receipt": {}}

static func _is_transaction_projection(source: String) -> bool:
	var encoded := source.substr("command_id=".length())
	var decoded: Variant = JSON.parse_string(encoded)
	if typeof(decoded) != TYPE_STRING or JSON.stringify(decoded) != encoded:
		return false
	return _is_prefixed_digest(str(decoded), "transaction_id.")

static func _is_prefixed_digest(value: String, prefix: String) -> bool:
	if not value.begins_with(prefix) or value.length() != prefix.length() + 64:
		return false
	var digest := value.substr(prefix.length())
	for index: int in range(digest.length()):
		if "0123456789abcdef".find(digest.substr(index, 1)) < 0:
			return false
	return true

static func make_defaults() -> Dictionary:
	return {
		"messages": {"priscilla": [], "lavinia": [], "sylvia": []},
		"read_watermarks": {"priscilla": 0, "lavinia": 0, "sylvia": 0},
		"solo_actions": {},
		"group_action": {
			"state": "INACTIVE",
			"action_id": null,
			"day": null,
			"participant_ids": ["priscilla", "lavinia"],
			"inviter_id": null,
			"opened_ids": [],
			"replied_ids": [],
			"history_generated": false,
			"transaction_id": null,
		},
		"schedule_source_receipts": {},
		"sylvia_hospital_witness_receipts": {},
		"transaction_receipts": {},
		"next_sequence": 1,
	}
