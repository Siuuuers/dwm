class_name ContactsPresentationPort
extends RefCounted

const CONTACT_STATE := preload("res://scripts/domain/contact/ContactInvitationState.gd")
const LOCALES := ["en", "zh-CN", "zh-HK", "ja", "ko"]

var _game_state: Object = null
var _command_port: Object = null


func configure(game_state: Object, command_port: Object) -> Dictionary:
	if game_state == null or not game_state.has_method("capture_scene_contact_context") \
			or typeof(game_state.get("contacts")) != TYPE_DICTIONARY \
			or command_port == null or not command_port.has_method("request_open_contact"):
		return _fail(&"invalid_contacts_presentation_configuration")
	if _game_state != null:
		if _game_state != game_state or _command_port != command_port:
			return _fail(&"contacts_presentation_already_configured")
		return _ok({})
	_game_state = game_state
	_command_port = command_port
	return _ok({})


func get_projection(friend_id: String, primary: String = "en", secondary: String = "") -> Dictionary:
	if _game_state == null: return _fail(&"contacts_presentation_unconfigured")
	return _scene_projection_current(friend_id, primary.replace("_", "-"), secondary.replace("_", "-"))

func open_friend(friend_id: String, primary: String = "en", secondary: String = "") -> Dictionary:
	if _game_state == null: return _fail(&"contacts_presentation_unconfigured")
	return _scene_open_friend(friend_id, primary.replace("_", "-"), secondary.replace("_", "-"))

func prepare_ordinary_reply(friend_id: String, reply_id: String, primary: String = "en") -> Dictionary:
	if not _ordinary_enabled(): return _fail(&"ordinary_reply_unconfigured")
	return _command_port.prepare_ordinary_reply(friend_id, reply_id, primary.replace("_", "-"))


func acknowledge_ordinary_reply(command: Dictionary, rendered_line: Dictionary,
		primary: String = "en", secondary: String = "") -> Dictionary:
	if not _ordinary_enabled(): return _fail(&"ordinary_reply_unconfigured")
	var committed: Dictionary = _command_port.acknowledge_ordinary_reply(command, rendered_line)
	if not committed.get("ok", false): return committed
	return get_projection(str(command.friend_id), primary, secondary)


func get_pending_ordinary_reply() -> Dictionary:
	if not _ordinary_enabled(): return _ok({})
	return _command_port.get_pending_ordinary_reply()


func cancel_pending_ordinary_reply(command: Dictionary) -> Dictionary:
	if not _ordinary_enabled(): return _ok({"cancelled": false})
	return _command_port.cancel_pending_ordinary_reply(command)


func _ordinary_enabled() -> bool:
	return _command_port != null and _command_port.has_method("prepare_ordinary_reply")

static func _ok(value: Dictionary) -> Dictionary:
	return {"ok": true, "code": &"ok", "value": value, "receipt": {}}


static func _fail(code: StringName, entry_id: String = "") -> Dictionary:
	return {"ok": false, "code": code, "details": {"entry_id": entry_id}, "receipt": {}}

func _scene_projection_current(friend_id: String, primary: String, secondary: String) -> Dictionary:
	if not _game_state.has_method("capture_scene_contact_context"): return _fail(&"scene_contact_context_unavailable")
	var context: Variant = _game_state.call(&"capture_scene_contact_context")
	if not context is Dictionary or not context.get("ok", false) or not context.get("value") is Dictionary:
		return _fail(&"scene_contact_context_unavailable")
	var state: Dictionary = _game_state.get("contacts")
	if context.value.get("contacts_sha256") != CONTACT_STATE._s_hash(state): return _fail(&"scene_contact_context_stale")
	return _scene_project(state, friend_id, primary, secondary, str(context.value.get("registration_sha256", "")))

func _scene_project(state: Dictionary, friend_id: String, primary: String, secondary: String, registration: String) -> Dictionary:
	if (friend_id != "" and friend_id not in CONTACT_STATE.FRIEND_IDS) or primary not in LOCALES \
			or (secondary != "" and secondary not in LOCALES) or primary == secondary \
			or not CONTACT_STATE._s_projection_shape(state):
		return _fail(&"invalid_contacts_projection_request")
	var definitions := {}
	if not friend_id.is_empty():
		var loaded := CONTACT_STATE.capture_scene_definitions(registration)
		if not loaded.ok: return loaded
		definitions = loaded.value
	var entries: Array = []
	var unread := {}
	for friend: String in CONTACT_STATE.FRIEND_IDS:
		unread[friend] = false
		for message: Dictionary in state.messages[friend]:
			if message.direction == "incoming" and message.sequence > state.read_watermarks[friend]: unread[friend] = true
			if friend != friend_id: continue
			var texts := CONTACT_STATE.scene_message_texts(message, primary, secondary, definitions)
			if not texts.ok: return texts
			entries.append({"id": message.message_id, "outgoing": message.direction == "outgoing", "texts": texts.value})
	var choices: Array = []
	if friend_id != "":
		var available := CONTACT_STATE._scene_reply_choices(state, friend_id, primary, definitions)
		if not available.get("ok", false): return available
		choices = available.value
	return _ok({"friend_id": friend_id, "entries": entries, "unread": unread, "ordinary_choices": choices})

func _scene_open_friend(friend_id: String, primary: String, secondary: String) -> Dictionary:
	if friend_id not in CONTACT_STATE.FRIEND_IDS: return _fail(&"unknown_friend")
	var projected := _scene_projection_current(friend_id, primary, secondary)
	if not projected.get("ok", false) or not projected.value.unread[friend_id]: return projected
	var committed: Dictionary = _command_port.call(&"request_open_contact", friend_id,
		_scene_admit_candidate.bind(friend_id, primary, secondary))
	return _scene_projection_current(friend_id, primary, secondary) if committed.get("ok", false) else committed

func _scene_admit_candidate(preview: Dictionary, friend_id: String, primary: String, secondary: String) -> Dictionary:
	var value: Variant = preview.get("value")
	var receipt: Variant = preview.get("receipt")
	if not value is Dictionary or not value.get("candidate") is Dictionary \
			or not receipt is Dictionary or not CONTACT_STATE._s_digest(receipt.get("registration_sha256")):
		return _fail(&"contact_preview_malformed")
	return _scene_project(value.candidate, friend_id, primary, secondary, receipt.registration_sha256)
