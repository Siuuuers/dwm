extends Control
class_name HospitalScene


const _PORT_METHODS: Array[String] = ["begin", "complete"]
const _CONTACTS := preload("res://scripts/domain/contact/ContactInvitationState.gd")
const _FROZEN_CONTEXT := preload("res://scripts/narrative/HospitalFrozenContext.gd")

static func art_participants(contacts: Dictionary, context: Dictionary, committed_schedule: Dictionary = {}) -> Array[String]:
	if context.has("presentation"):
		var checked := _FROZEN_CONTEXT.validate(context)
		if checked.get("ok", false) and context.presentation.fields.sylvia_eligible:
			return ["sylvia"]
		return []
	if context.get("kind") != "hospital" or not context.get("source_entry_ids") is Array \
			or not context.get("miss_receipt_ids") is Array or context.get("day") not in range(1, 8):
		return []
	var witnesses: Variant = contacts.get("sylvia_hospital_witness_receipts", {})
	if not witnesses is Dictionary: return []
	for value: Variant in witnesses.values():
		if not value is Dictionary: continue
		var witness: Dictionary = value
		if witness.get("kind") != "sylvia_hospital_witness" \
				or int(witness.get("care_followup_day", -1)) != int(context.day) + 1:
			continue
		if witness.get("resolution_kind") == "condition_hospital":
			if str(witness.get("source_receipt_id", "")) in context.source_entry_ids \
					and str(witness.get("hospital_miss_receipt_id", "")) in context.miss_receipt_ids:
				return ["sylvia"]
		elif witness.get("resolution_kind") == "schedule_done" \
				and str(witness.get("schedule_entry_id", "")) in context.source_entry_ids:
			return ["sylvia"]
	if committed_schedule.get("day") == context.day:
		for entry: Dictionary in committed_schedule.get("entries", []):
			if entry.get("action_kind") != "solo" or entry.get("participants") != ["sylvia"] \
					or str(entry.get("schedule_entry_id", "")) not in context.source_entry_ids: continue
			var found: Dictionary = _CONTACTS.get_schedule_source_receipt(contacts, str(entry.get("source_receipt_id", "")))
			if not found.get("ok", false): continue
			var receipt: Dictionary = found.value.receipt
			if receipt.get("action_id") == entry.get("action_id") and receipt.get("day") == context.day \
					and receipt.get("participants") == ["sylvia"]:
				return ["sylvia"]
	return []

var _presentation_port: Object = null
var _presentation_command: Dictionary = {}


func configure_presentation(port: Object, presentation_command: Dictionary) -> Dictionary:
	if port == null or not _has_methods(port, _PORT_METHODS):
		return _fail(&"invalid_presentation_port", "the presentation port contract is incomplete")
	if presentation_command.is_empty():
		return _fail(&"invalid_presentation_command", "a presentation command is required")
	if presentation_command.get("context") is Dictionary and presentation_command.context.has("presentation"):
		var frozen := _FROZEN_CONTEXT.validate(presentation_command.context)
		if not frozen.get("ok", false): return frozen
	if _presentation_port != null and _presentation_port != port:
		return _fail(&"presentation_port_already_configured",
			"a configured scene never adopts a replacement port")
	_presentation_port = port
	_presentation_command = presentation_command.duplicate(true)
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(_presentation_command)
	return {"ok": true, "code": &"ok",
		"value": {"port_instance_id": port.get_instance_id()}, "receipt": {}}


func is_presentation_configured() -> bool:
	return _presentation_port != null and not _presentation_command.is_empty()


func get_presentation_projection() -> Dictionary:
	return _presentation_command if not _presentation_command.is_empty() else {}


static func _has_methods(target: Object, methods: Array[String]) -> bool:
	for method_name: String in methods:
		if not target.has_method(method_name):
			return false
	return true


static func _fail(code: StringName, message: String) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": {}}
