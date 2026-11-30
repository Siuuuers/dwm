class_name RunLifecycle
extends RefCounted


const SCENE_EVENT_CONTRACT := preload("res://scripts/domain/narrative/SceneEventContract.gd")

const _ISSUER_RECEIPT_KEYS: Array[String] = ["counter", "namespace", "numeric_value", "purpose", "receipt_id", "token"]
const RESTORE_PROVENANCE_KEYS: Array[String] = [
	"identity_allocation_receipt_id", "remap_receipt_id", "remap_receipt_provenance",
	"restore_transaction_id", "source_branch_id", "source_causal_day_instance",
	"source_desktop_timeline_generation", "source_issuer_observed_counter", "transaction_remap_sha256",
]

var _scene_runtime := false
var _completed_registration_sha256 := ""
var _scene_issuer: Object
var _run_id := ""
var _dark_mode := false
var _day := 1
var _state := &"PLAYING"
var _branch_id := ""
var _desktop_timeline_generation := 0
var _causal_day_instance := ""
const EMPTY_RECEIPT := {}
var _causal_day_instance_issuer_receipt: Dictionary = EMPTY_RECEIPT
var _restore_provenance: Variant = null

func reset(run_id: String, branch_id: String, desktop_timeline_generation: int,
		causal_day_instance: String, identity_allocation_receipt: Dictionary, dark_mode: bool) -> void:
	_scene_runtime = false
	_completed_registration_sha256 = ""
	_run_id = run_id
	_dark_mode = dark_mode
	_day = 1
	_state = &"PLAYING"
	_branch_id = branch_id
	_desktop_timeline_generation = desktop_timeline_generation
	_causal_day_instance = causal_day_instance
	var receipt: Variant = identity_allocation_receipt.get("causal_day_instance_issuer_receipt")
	_causal_day_instance_issuer_receipt = receipt if receipt is Dictionary else EMPTY_RECEIPT
	_causal_day_instance_issuer_receipt.make_read_only()
	_restore_provenance = null

func get_desktop_identity_context(include_receipt: bool = true) -> Dictionary:
	var identity := {
		"run_id": _run_id, "branch_id": _branch_id,
		"desktop_timeline_generation": _desktop_timeline_generation,
		"causal_day_instance": _causal_day_instance,
	}
	if include_receipt:
		identity["causal_day_instance_issuer_receipt"] = _causal_day_instance_issuer_receipt
	return identity

func get_run_id() -> String:
	return _run_id

func is_dark_mode() -> bool:
	return not _scene_runtime and _dark_mode

func get_day() -> int:
	return _day

func get_state() -> StringName:
	return _state

func set_preview_day(target_day: int) -> void:
	if not _scene_runtime:
		_day = clampi(target_day, 1, 7)


func is_completed_scene_passage() -> bool:
	return _scene_runtime and _state == &"COMPLETED"

static func is_scene(data: Dictionary) -> bool:
	return not data.has("day")

func is_scene_run() -> bool:
	return _scene_runtime

func to_dict() -> Dictionary:
	if _scene_runtime:
		var scene := get_desktop_identity_context()
		scene["state"] = String(_state)
		scene["restore_provenance"] = _restore_provenance
		if not _completed_registration_sha256.is_empty():
			scene["completed_registration_sha256"] = _completed_registration_sha256
		return scene
	return {
		"run_id": _run_id,
		"dark_mode": _dark_mode,
		"day": _day,
		"state": String(_state),
		"active_resolution_plan": null,
		"ending_plan": null,
		"branch_id": _branch_id,
		"desktop_timeline_generation": _desktop_timeline_generation,
		"causal_day_instance": _causal_day_instance,
		"causal_day_instance_issuer_receipt": _causal_day_instance_issuer_receipt,
		"restore_provenance": _restore_provenance,
		"active_condition_hospital_plan": null,
		"condition_hospital_history": {},
		"terminal_intent_handoff": null,
	}

func is_uninstalled_backup(data: Dictionary) -> bool:
	return var_to_bytes(data) == var_to_bytes(RunLifecycle.new().to_dict())

func restore_uninstalled_backup(data: Dictionary) -> Dictionary:
	if not is_uninstalled_backup(data):
		return _fail(&"invalid_uninstalled_lifecycle", "exact cold lifecycle required")
	reset("", "", 0, "", {}, false)
	return {"ok": true}

func commit_restore(candidate: Dictionary) -> Dictionary:
	var checked := validate_scene(candidate, _scene_issuer)
	if not checked.ok: return checked
	_run_id = candidate.run_id
	_branch_id = candidate.branch_id
	_desktop_timeline_generation = candidate.desktop_timeline_generation
	_causal_day_instance = candidate.causal_day_instance
	_causal_day_instance_issuer_receipt = checked.value.receipt
	_restore_provenance = candidate.restore_provenance
	if _restore_provenance != null:
		var child: Dictionary = _restore_provenance.remap_receipt_provenance
		if not (_restore_provenance.is_read_only() and child.is_read_only() and child.source_ids.is_read_only()):
			var sources: Array = child.source_ids.duplicate()
			sources.make_read_only()
			child = child.merged({"source_ids": sources}, true)
			child.make_read_only()
			_restore_provenance = _restore_provenance.merged({"remap_receipt_provenance": child}, true)
			_restore_provenance.make_read_only()
	_scene_runtime = true
	_completed_registration_sha256 = candidate.get("completed_registration_sha256", "")
	_state = StringName(candidate.state)
	return {"ok": true}


static func _validate_desktop_identity(data: Dictionary) -> String:
	if typeof(data["branch_id"]) != TYPE_STRING or str(data["branch_id"]).strip_edges().is_empty():
		return "branch_id must be a nonblank String"
	if typeof(data["desktop_timeline_generation"]) != TYPE_INT or int(data["desktop_timeline_generation"]) < 0:
		return "desktop_timeline_generation must be a nonnegative integer"
	if typeof(data["causal_day_instance"]) != TYPE_STRING or str(data["causal_day_instance"]).strip_edges().is_empty():
		return "causal_day_instance must be a nonblank String"
	if typeof(data["causal_day_instance_issuer_receipt"]) != TYPE_DICTIONARY:
		return "causal_day_instance_issuer_receipt must be an object"
	var receipt: Dictionary = data["causal_day_instance_issuer_receipt"]
	if receipt.size() != _ISSUER_RECEIPT_KEYS.size() or not receipt.has_all(_ISSUER_RECEIPT_KEYS):
		return "causal_day_instance_issuer_receipt has an unexpected member set"
	if str(receipt.get("purpose", "")) != "causal_day_instance":
		return "causal_day_instance_issuer_receipt.purpose must be causal_day_instance"
	if str(receipt.get("token", "")) != str(data["causal_day_instance"]):
		return "causal_day_instance_issuer_receipt.token must equal causal_day_instance"
	if data["restore_provenance"] != null:
		if typeof(data["restore_provenance"]) != TYPE_DICTIONARY:
			return "restore_provenance must be null or an object"
		var provenance: Dictionary = data["restore_provenance"]
		if provenance.size() != RESTORE_PROVENANCE_KEYS.size() or not provenance.has_all(RESTORE_PROVENANCE_KEYS):
			return "restore_provenance has an unexpected member set"
	return ""

static func _fail(code: StringName, message: String) -> Dictionary:
	return {"ok": false, "code": code, "message": message}


const SCENE_LIFECYCLE_KEYS := ["run_id", "branch_id", "desktop_timeline_generation", "causal_day_instance",
	"causal_day_instance_issuer_receipt", "restore_provenance", "state"]

func configure_scene_issuer(issuer: Object) -> Dictionary:
	if not is_instance_valid(issuer) or not issuer.has_method("verify_issued") or not issuer.has_method("validate_child"):
		return _fail(&"scene_identity_issuer_required", "")
	if _scene_issuer != null and _scene_issuer != issuer: return _fail(&"scene_identity_issuer_conflict", "")
	_scene_issuer = issuer
	return {"ok": true}

static func validate_scene(data: Dictionary, issuer: Object) -> Dictionary:
	var expected_size := SCENE_LIFECYCLE_KEYS.size() + int(data.has("scene_assignment"))
	if data.has("completed_registration_sha256"):
		if data.get("state") != "COMPLETED" \
				or not SCENE_EVENT_CONTRACT._hash(data.completed_registration_sha256):
			return _fail(&"invalid_scene_lifecycle", "completion registration requires ordinary completed passage")
		expected_size += 1
	if data.size() != expected_size or not data.has_all(SCENE_LIFECYCLE_KEYS) or typeof(data.get("run_id")) != TYPE_STRING or data.run_id.is_empty() \
			or typeof(data.get("state")) != TYPE_STRING or data.state not in ["PLAYING", "COMPLETED"]:
		return _fail(&"invalid_scene_lifecycle", "")
	var identity_error := _validate_desktop_identity(data)
	if not identity_error.is_empty(): return _fail(&"invalid_scene_lifecycle", identity_error)
	if not is_instance_valid(issuer): return _fail(&"scene_identity_issuer_required", "")
	var proven: Dictionary = issuer.verify_issued(data.causal_day_instance_issuer_receipt, &"causal_day_instance")
	if not proven.get("ok", false): return proven
	if data.restore_provenance != null:
		var provenance: Dictionary = data.restore_provenance
		for key: String in ["restore_transaction_id", "identity_allocation_receipt_id", "remap_receipt_id",
				"source_branch_id", "source_causal_day_instance", "transaction_remap_sha256"]:
			if typeof(provenance[key]) != TYPE_STRING or provenance[key].is_empty():
				return _fail(&"invalid_scene_restore_provenance", key)
		if typeof(provenance.source_desktop_timeline_generation) != TYPE_INT \
				or provenance.source_desktop_timeline_generation < 0 \
				or typeof(provenance.source_issuer_observed_counter) != TYPE_INT \
				or provenance.source_issuer_observed_counter < 0 \
				or not provenance.remap_receipt_provenance is Dictionary:
			return _fail(&"invalid_scene_restore_provenance", "")
		var child: Dictionary = issuer.validate_child(provenance.remap_receipt_provenance, &"continuation_operation")
		if not child.get("ok", false): return child
		if provenance.remap_receipt_provenance.get("child_id") != provenance.remap_receipt_id:
			return _fail(&"invalid_scene_restore_provenance", "remap identity mismatch")
	return proven
