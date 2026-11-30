class_name DesktopConsequenceRestoreParticipant
extends RefCounted


var _state: Object = null

func _init(state: Object) -> void:
	_state = state

func prepare(input: Dictionary) -> Dictionary:
	if typeof(input.get("state")) != TYPE_DICTIONARY:
		return _fail(&"invalid_consequence_input", "consequence participant requires input.state")
	var prepared: Dictionary = _state.prepare_restore(input.state)
	if not prepared.ok: return prepared
	return {"ok": true, "code": &"ok", "value": {"consequence_plan": prepared.value.candidate}}

func capture() -> Dictionary:
	return _state.capture()

func apply_silent(plan: Dictionary) -> Dictionary:
	return _state.commit(plan)

func rollback_silent(backup: Dictionary) -> Dictionary:
	if typeof(backup.get("state")) != TYPE_DICTIONARY:
		return _fail(&"invalid_consequence_backup", "rollback_silent requires backup.state")
	return _state.rollback(backup)

func finalize() -> Dictionary:
	return {"ok": true, "code": &"ok"}

static func _fail(code: StringName, message: String) -> Dictionary:
	return {"ok": false, "code": code, "message": message}
