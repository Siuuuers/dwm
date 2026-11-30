class_name ContactCommandPort
extends RefCounted


var _game_state: Object = null
var _identity_issuer: Object = null


func configure(game_state: Object, identity_issuer: Object) -> Dictionary:
	if game_state == null or identity_issuer == null:
		return _fail(&"invalid_contact_command_port_configuration", "both dependencies are required")
	var required := ["configure_identity_issuer", "open_contact", "preview_open_contact", "capture_scene_contact_context"]
	for method: String in required:
		if not game_state.has_method(method):
			return _fail(&"invalid_contact_game_state", "missing " + method)
	for method: String in ["issue", "verify_issued"]:
		if not identity_issuer.has_method(method):
			return _fail(&"invalid_contact_identity_issuer", "missing " + method)
	if _game_state != null or _identity_issuer != null:
		if _game_state != game_state or _identity_issuer != identity_issuer:
			return _fail(&"contact_command_port_already_configured", "replacement refused")
		return {"ok": true, "code": &"ok", "value": {
			"game_state_instance_id": _game_state.get_instance_id(),
			"issuer_instance_id": _identity_issuer.get_instance_id(),
			"already_configured": true,
		}, "receipt": {}}
	var configured: Variant = game_state.call(&"configure_identity_issuer", identity_issuer)
	if typeof(configured) != TYPE_DICTIONARY or not (configured as Dictionary).get("ok", false):
		return _fail(&"contact_identity_injection_failed", "GameState rejected the issuer")
	if int((configured as Dictionary).get("value", {}).get("issuer_instance_id", 0)) \
			!= identity_issuer.get_instance_id():
		return _fail(&"contact_identity_mismatch", "GameState retained another issuer")
	_game_state = game_state
	_identity_issuer = identity_issuer
	return {"ok": true, "code": &"ok", "value": {
		"game_state_instance_id": _game_state.get_instance_id(),
		"issuer_instance_id": _identity_issuer.get_instance_id(),
		"already_configured": false,
	}, "receipt": {}}


static func _fail(code: StringName, message: String, details: Dictionary = {}) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}


const NO_PENDING_REPLY := {}
var _ordinary_pending: Dictionary = NO_PENDING_REPLY
var _ordinary_completed: Dictionary = {}

func get_pending_ordinary_reply() -> Dictionary:
	if _scene_busy: return _fail(&"scene_contact_reentrant", "")
	_discard_stale_ordinary_pending()
	return {"ok": true, "value": _ordinary_pending}

func cancel_pending_ordinary_reply(command: Dictionary) -> Dictionary:
	if _scene_busy: return _fail(&"scene_contact_reentrant", "")
	if command.is_empty() or not command.get("command_id") is String:
		return _fail(&"ordinary_render_identity_mismatch", "")
	if _ordinary_pending.is_empty():
		return {"ok": true, "value": {"cancelled": false}}
	if command != _ordinary_pending.command:
		return _fail(&"ordinary_render_identity_mismatch", "")
	_ordinary_pending = NO_PENDING_REPLY
	return {"ok": true, "value": {"cancelled": true}}

func _discard_stale_ordinary_pending() -> void:
	if not _ordinary_pending.is_empty() and not _scene_command_live(_ordinary_pending.command):
		_ordinary_pending = NO_PENDING_REPLY
		_ordinary_completed = {}

const _SCENE_STATE := preload("res://scripts/domain/contact/ContactInvitationState.gd")
var _scene_busy := false

func _scene_context() -> Dictionary:
	if _game_state == null or not _game_state.has_method("capture_scene_contact_context"):
		return _fail(&"scene_contact_context_unavailable", "")
	var captured: Variant = _game_state.call(&"capture_scene_contact_context")
	if not captured is Dictionary or not captured.get("ok", false) or not captured.get("value") is Dictionary:
		return _fail(&"scene_contact_context_unavailable", "")
	var context: Dictionary = captured.value
	if not _SCENE_STATE._has_exact_keys(context, _SCENE_STATE._SCENE_CONTEXT_KEYS) \
			or not _SCENE_STATE._s_json(context) or context.contacts_sha256 != _SCENE_STATE._s_hash(_game_state.get("contacts")):
		return _fail(&"scene_contact_context_invalid", "")
	return captured

func _scene_issue() -> Dictionary:
	if _identity_issuer == null: return _fail(&"contact_command_port_unconfigured", "")
	var issued: Variant = _identity_issuer.call(&"issue", &"transaction_id")
	if not issued is Dictionary or not issued.get("ok", false) or not issued.get("value") is Dictionary:
		return _fail(&"contact_command_issue_failed", "")
	var value: Dictionary = issued.value
	if not value.get("issuer_receipt") is Dictionary or typeof(value.get("token")) != TYPE_STRING \
			or value.issuer_receipt.get("token") != value.token or not _SCENE_STATE._s_equal(issued.get("receipt"), value.issuer_receipt):
		return _fail(&"contact_command_issue_malformed", "")
	var verified: Variant = _identity_issuer.call(&"verify_issued", value.issuer_receipt, &"transaction_id")
	if not verified is Dictionary or not verified.get("ok", false): return _fail(&"contact_command_issue_unverified", "")
	return {"ok": true, "value": value}

func request_open_contact(friend_id: String, guard: Callable = Callable()) -> Dictionary:
	if _scene_busy: return _fail(&"scene_contact_reentrant", "")
	_scene_busy = true
	var result := _scene_open_owned(friend_id, guard)
	_scene_busy = false
	return result

func _scene_open_owned(friend_id: String, guard: Callable) -> Dictionary:
	if friend_id not in _SCENE_STATE.FRIEND_IDS: return _fail(&"scene_contact_command_unavailable", "")
	var prior := _scene_context()
	if not prior.ok: return prior
	var issued := _scene_issue()
	if not issued.ok: return issued
	var value: Dictionary = issued.value
	var preview: Variant = _game_state.call(&"preview_open_contact", friend_id, value.token, value.issuer_receipt)
	if not preview is Dictionary or not preview.get("ok", false):
		return preview.duplicate(true) if preview is Dictionary else _fail(&"contact_preview_malformed", "")
	if guard.is_valid():
		var admitted: Variant = guard.call(preview)
		if not admitted is Dictionary or not admitted.get("ok", false):
			return admitted.duplicate(true) if admitted is Dictionary else _fail(&"contact_content_guard_malformed", "")
	var current := _scene_context()
	if not current.ok or not _SCENE_STATE._s_equal(current.value, prior.value): return _fail(&"contact_preview_stale", "")
	var result: Variant = _game_state.call(&"open_contact", friend_id, value.token, value.issuer_receipt)
	if not result is Dictionary: return _fail(&"contact_command_result_malformed", "")
	return result if result.get("ok", false) else result.duplicate(true)

func prepare_ordinary_reply(friend_id: String, reply_id: String, locale: String = "en") -> Dictionary:
	if _scene_busy: return _fail(&"scene_contact_reentrant", "")
	_scene_busy = true
	var result := _prepare_scene_reply_owned(friend_id, reply_id, locale)
	_scene_busy = false
	return result

func _prepare_scene_reply_owned(friend_id: String, reply_id: String, locale: String) -> Dictionary:
	for method: String in ["preview_scene_contact_reply", "commit_scene_contact_reply", "validate_live_session"]:
		if not _game_state.has_method(method): return _fail(&"scene_contact_reply_unconfigured", "")
	_discard_stale_ordinary_pending()
	if not _ordinary_pending.is_empty():
		var held: Dictionary = _ordinary_pending.command
		return {"ok": true, "value": _ordinary_pending} if held.friend_id == friend_id \
			and held.reply_id == reply_id and held.locale == locale else _fail(&"ordinary_reply_still_pending", "")
	var prior := _scene_context()
	if not prior.ok: return prior
	var issued := _scene_issue()
	if not issued.ok: return issued
	var value: Dictionary = issued.value
	var preview: Variant = _game_state.call(&"preview_scene_contact_reply", friend_id, reply_id, locale,
		value.token, value.issuer_receipt)
	if not preview is Dictionary or not preview.get("ok", false):
		return preview.duplicate(true) if preview is Dictionary else _fail(&"ordinary_preview_malformed", "")
	var material: Variant = preview.get("value")
	if not _SCENE_STATE._has_exact_keys(material, ["command"]) or not material.get("command") is Dictionary: return _fail(&"ordinary_preview_malformed", "")
	var command: Dictionary = material.command
	if not _SCENE_STATE._has_exact_keys(command, ["command_id", "command_issuer_receipt", "friend_id", "reply_id",
			"incoming_message_id", "locale", "context", "rendered_line", "live_session"]) \
			or command.command_id != value.token or not _SCENE_STATE._s_equal(command.command_issuer_receipt, value.issuer_receipt) \
			or command.friend_id != friend_id or command.reply_id != reply_id or command.locale != locale \
			or not command.rendered_line is Dictionary or not _scene_command_equal(command, command) \
			or not _SCENE_STATE._s_equal(command.context, prior.value) \
			or not _scene_command_live(command): return _fail(&"ordinary_preview_malformed", "")
	var choices := _SCENE_STATE.scene_reply_choices(_game_state.get("contacts"), friend_id, locale, command.context.registration_sha256)
	if not choices.get("ok", false): return choices
	var found := false
	for choice: Dictionary in choices.value:
		if choice.reply_id == reply_id and choice.incoming_message_id == command.incoming_message_id \
				and _SCENE_STATE._s_equal(command.rendered_line, {"view_token": value.token, "line_id": choice.line_id, "text": choice.text}): found = true
	if not found: return _fail(&"scene_contact_reply_unavailable", "")
	_ordinary_pending = material.duplicate(true)
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(_ordinary_pending)
	_ordinary_completed = {}
	return preview

func acknowledge_ordinary_reply(command: Dictionary, rendered_line: Dictionary) -> Dictionary:
	if _scene_busy: return _fail(&"scene_contact_reentrant", "")
	_scene_busy = true
	var result := _acknowledge_scene_reply_owned(command, rendered_line)
	_scene_busy = false
	return result

func _acknowledge_scene_reply_owned(command: Dictionary, rendered_line: Dictionary) -> Dictionary:
	if not _ordinary_completed.is_empty() and _scene_command_equal(_ordinary_completed.command, command) \
			and _SCENE_STATE._s_equal(rendered_line, command.get("rendered_line")):
		var live: Variant = _game_state.call(&"validate_live_session", command.live_session)
		return _ordinary_completed.result.duplicate(true) if live is Dictionary and live.get("ok", false) else _fail(&"scene_contact_session_stale", "")
	if _ordinary_pending.is_empty() or not _scene_command_equal(command, _ordinary_pending.command) \
			or not _SCENE_STATE._s_equal(rendered_line, _ordinary_pending.command.rendered_line):
		_discard_stale_ordinary_pending()
		return _fail(&"ordinary_render_identity_mismatch", "")
	var held: Dictionary = _ordinary_pending.command
	_discard_stale_ordinary_pending()
	if _ordinary_pending.is_empty(): return _fail(&"ordinary_render_identity_mismatch", "")
	var result: Variant = _game_state.call(&"commit_scene_contact_reply", held, held.rendered_line)
	if not result is Dictionary: return _fail(&"contact_command_result_malformed", "")
	if result.get("ok", false):
		_ordinary_completed = {"command": held, "result": result.duplicate(true)}
		_ordinary_pending = NO_PENDING_REPLY
		return result
	return result.duplicate(true)

func _scene_command_live(command: Dictionary) -> bool:
	if not command.get("context") is Dictionary or not command.has("live_session") \
			or not _game_state.has_method("validate_live_session"): return false
	var live: Variant = _game_state.call(&"validate_live_session", command.live_session)
	if not live is Dictionary or not live.get("ok", false): return false
	var context := _scene_context()
	return context.get("ok", false) and _SCENE_STATE._s_equal(context.value, command.context)

static func _scene_command_equal(a: Dictionary, b: Dictionary) -> bool:
	if not a.has("live_session") or not b.has("live_session") or a.live_session != b.live_session: return false
	var left: Dictionary = a.duplicate()
	var right: Dictionary = b.duplicate()
	left.erase("live_session")
	right.erase("live_session")
	return _SCENE_STATE._s_equal(left, right)
