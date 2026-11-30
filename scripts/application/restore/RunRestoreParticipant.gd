class_name RunRestoreParticipant
extends RefCounted


var _owner: Object = null
var _scene_creation_owner: Object

func _init(owner: Object) -> void:
	_owner = owner

func has_new_run_replacement() -> bool:
	return _owner.has_new_run_replacement()

func capture_live_session() -> Dictionary:
	return _owner.capture_live_session()

func validate_live_session_activation(ticket: Dictionary) -> Dictionary:
	return _owner.validate_live_session_activation(ticket)

func activate_live_session(ticket: Dictionary) -> Dictionary:
	return _owner.activate_live_session(ticket)

func activate_loaded_session(ticket: Dictionary) -> Dictionary:
	return _owner.activate_loaded_session(ticket)

func _prepare_admitted_snapshot(snapshot: Dictionary) -> Dictionary:
	_scene_creation_owner = null
	return {"ok": true, "code": &"ok", "value": {"run_plan": {"snapshot": snapshot}}}

func prepare_scene_new_run_snapshot_input(allocation_candidate: Dictionary, entry_id: String,
		occurrence: String) -> Dictionary:
	return _owner.prepare_scene_new_run_snapshot_input(allocation_candidate, entry_id, occurrence)

func prepare_scene_new_run(snapshot: Dictionary, issuer: Object, creation_owner: Object) -> Dictionary:
	_scene_creation_owner = null
	var prepared: Dictionary = _owner.prepare_scene_new_run(snapshot, issuer, creation_owner)
	if not prepared.get("ok", false): return prepared
	_scene_creation_owner = creation_owner
	return prepared

func capture() -> Dictionary:
	return _owner.capture_restore_state()

func apply_silent(plan: Dictionary) -> Dictionary:
	if not is_same(_scene_creation_owner, null):
		var applied: Dictionary = _owner.apply_scene_new_run_silent(plan, _scene_creation_owner)
		if applied.get("ok", false):
			_scene_creation_owner = null
		return applied
	return _owner.apply_restore_silent(plan)

func rollback_silent(backup: Dictionary) -> Dictionary:
	return _owner.rollback_restore_silent(backup)

func finalize() -> Dictionary:
	return _owner.finalize_restore()
