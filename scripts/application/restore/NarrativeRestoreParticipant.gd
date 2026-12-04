class_name NarrativeRestoreParticipant
extends RefCounted

signal scene_activation_confirmed(operation_id: String)
signal scene_activation_failed(operation_id: String, result: Dictionary)

const FROZEN_RUN := preload("res://scripts/narrative/FrozenRunContext.gd")

var _owner: Object
var _prepared_scene_checkpoint: Dictionary = {}
var _scene_operation := ""
var _scene_activation_in_call := false
var _scene_activation_proof := false
var _scene_activation_notified := false
var _scene_activation_failure: Dictionary = {}

var _prepared_scene_arrival_cues: Array = []
var _prepared_scene_presentation_checkpoint := false

func _init(owner: Object) -> void:
	_owner = owner

func prepare_scene_load(snapshot: Dictionary) -> Dictionary:
	_prepared_scene_arrival_cues = []
	_prepared_scene_presentation_checkpoint = false
	_prepared_scene_checkpoint = snapshot.narrative_checkpoint
	# Only prioritize assets. The live scene still validates admission on input.
	if not snapshot.get("scene", {}).get("active_challenge", {}).is_empty() \
			and _prepared_scene_checkpoint.get("reading_session", {}).get("boundary") == "control" \
			and _owner is Node and _owner.is_inside_tree():
		var loader = _owner.get_node_or_null("/root/StartupLoader")
		if loader != null:
			loader.queue_resources(["res://scripts/ui/SceneChallengePanel.gd"], true)
	return {"ok": true, "value": {"narrative_plan": {"checkpoint": _prepared_scene_checkpoint}}}

func prepare_scene_new_run(snapshot: Dictionary, bundle: Dictionary, creation_owner: Object) -> Dictionary:
	_prepared_scene_checkpoint = {}
	if not is_instance_valid(creation_owner) or creation_owner.get_script() != load("res://autoload/SaveManager.gd") \
			or not _owner is Node or not _owner.is_inside_tree() \
			or creation_owner != _owner.get_node_or_null("/root/SaveManager"):
		return _fail(&"scene_creation_owner_required", "actual continuation owner required")
	var checkpoint: Dictionary = snapshot.narrative_checkpoint
	var expanded := preload("res://scripts/narrative/SoloReadingSession.gd").expanded_checkpoint_view(checkpoint)
	if not expanded.ok: return expanded
	var frames := FROZEN_RUN.derive_current_scene_frames(snapshot.scene, expanded.value.reading_session)
	if not frames.ok: return frames
	if not _owner.has_method("prepare_scene_reading_candidate") or not _owner.has_method("stage_scene_reading_restore"):
		return _content_unavailable("scene creation owner unavailable")
	var admitted: Dictionary = _owner.prepare_scene_reading_candidate(expanded, frames.value.entry_contexts)
	if not admitted.get("ok", false): return admitted
	_prepared_scene_arrival_cues = []
	var game: Node = _owner.get_node("/root/GameState")
	var presentation: Dictionary = game.prepare_scene_presentation_arrival(snapshot.scene, bundle, "")
	if not presentation.ok: return presentation
	_prepared_scene_presentation_checkpoint = presentation.value.autosave
	if bundle.get("audio_catalogue", {}).get("schema_version") == 3:
		var arrival: Dictionary = game.prepare_scene_audio_arrival(snapshot.scene, bundle, "")
		if not arrival.ok: return arrival
		_prepared_scene_arrival_cues = arrival.value.cues
	_prepared_scene_checkpoint = checkpoint
	return {"ok": true, "value": {"narrative_plan": {"checkpoint": checkpoint}}}

func apply_silent(plan: Dictionary) -> Dictionary:
	if typeof(plan.get("route_ready_token")) != TYPE_DICTIONARY:
		return _fail(&"missing_route_ready_token", "narrative apply requires the route-ready token")
	var checkpoint := _prepared_scene_checkpoint
	if checkpoint.is_empty() or typeof(plan.get("scene_restore_operation_id")) != TYPE_STRING \
			or plan.scene_restore_operation_id.strip_edges().is_empty() or not _owner.has_method("stage_scene_reading_restore"):
		return _fail(&"scene_restore_plan_invalid", "private prepared checkpoint and current operation required")
	if not is_same(plan.get("checkpoint"), checkpoint):
		return _fail(&"scene_restore_plan_invalid", "prepared checkpoint changed")
	var staged: Dictionary = _owner.stage_scene_reading_restore(checkpoint, plan.scene_restore_operation_id, true) \
		if plan.get("read_only_restore", false) else _owner.stage_scene_reading_restore(checkpoint, plan.scene_restore_operation_id)
	if not staged.get("ok", false): return staged
	if not _prepared_scene_arrival_cues.is_empty():
		_owner._scene_restore["arrival_audio_cues"] = _prepared_scene_arrival_cues
	if _prepared_scene_presentation_checkpoint:
		_owner._scene_restore["arrival_presentation_checkpoint"] = true
	_scene_operation = plan.scene_restore_operation_id
	_scene_activation_proof = false
	_scene_activation_notified = false
	_scene_activation_failure = {}
	return {"ok": true}

func capture() -> Dictionary:
	return _owner.capture_restore_state()

func rollback_silent(backup: Dictionary) -> Dictionary:
	_prepared_scene_arrival_cues = []
	_prepared_scene_presentation_checkpoint = false
	_prepared_scene_checkpoint = {}
	_scene_operation = ""
	_scene_activation_proof = false
	_scene_activation_notified = false
	_scene_activation_failure = {}
	return _owner.rollback_restore_silent(backup)

func finalize() -> Dictionary:
	return {"ok": true, "value": {"pending": true}}

func begin_scene_activation(operation_id: String) -> Dictionary:
	if operation_id.is_empty() or operation_id != _scene_operation or _scene_activation_in_call:
		return _fail(&"scene_activation_operation_invalid", "no matching staged scene operation")
	if not _scene_activation_failure.is_empty(): return _scene_activation_failure
	for method: String in ["begin_scene_activation", "validate_scene_activation"]:
		if not _owner.has_method(method): return _fail(&"scene_activation_owner_unavailable", "")
	if not _owner.has_signal("scene_activation_confirmed") or not _owner.has_signal("scene_activation_failed"):
		return _fail(&"scene_activation_owner_unavailable", "")
	if not _owner.is_connected("scene_activation_confirmed", _on_scene_activation_confirmed):
		_owner.connect("scene_activation_confirmed", _on_scene_activation_confirmed)
	if not _owner.is_connected("scene_activation_failed", _on_scene_activation_failed):
		_owner.connect("scene_activation_failed", _on_scene_activation_failed)
	_scene_activation_in_call = true
	var begun: Dictionary = _owner.begin_scene_activation(operation_id)
	_scene_activation_in_call = false
	if not begun.get("ok", false):
		_on_scene_activation_failed(operation_id, begun)
		return begun
	if not _scene_activation_failure.is_empty(): return _scene_activation_failure
	if _scene_activation_proof: _publish_scene_activation_confirmation()
	return begun

func _on_scene_activation_confirmed(operation_id: String) -> void:
	if operation_id != _scene_operation or not _scene_activation_failure.is_empty(): return
	_scene_activation_proof = true
	if not _scene_activation_in_call: _publish_scene_activation_confirmation()

func _publish_scene_activation_confirmation() -> void:
	if _scene_activation_notified or not validate_scene_activation(_scene_operation).get("ok", false): return
	_scene_activation_notified = true
	scene_activation_confirmed.emit(_scene_operation)

func _on_scene_activation_failed(operation_id: String, result: Dictionary) -> void:
	if operation_id != _scene_operation or not _scene_activation_failure.is_empty(): return
	_scene_activation_failure = result
	_scene_activation_proof = false
	scene_activation_failed.emit(operation_id, _scene_activation_failure)

func validate_scene_activation(operation_id: String) -> Dictionary:
	if operation_id.is_empty() or operation_id != _scene_operation or not _scene_activation_proof \
			or _scene_activation_in_call or not _scene_activation_failure.is_empty() \
			or not _owner.has_method("validate_scene_activation"):
		return _fail(&"scene_activation_unconfirmed", "matching native frontier proof required")
	return _owner.validate_scene_activation(operation_id)

func publish_scene_activation(operation_id: String) -> Dictionary:
	var checked := validate_scene_activation(operation_id)
	if not checked.ok: return checked
	if not _owner.has_method("publish_scene_activation"): return _fail(&"scene_activation_owner_unavailable", "")
	return _owner.publish_scene_activation(operation_id)

static func _content_unavailable(message: String) -> Dictionary:
	return {"ok": false, "code": &"NARRATIVE_CONTENT_UNAVAILABLE", "message": message,
		"details": {"cause": {"reason": "content_unavailable"}}}

static func _fail(code: StringName, message: String) -> Dictionary:
	return {"ok": false, "code": code, "message": message}


