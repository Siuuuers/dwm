class_name GameStateDesktopBoardPort
extends RefCounted


const _CAPABILITY_RULES := preload("res://scripts/domain/minesweeper/MinesweeperCapabilityRules.gd")
const _BOARD_SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")
const _BOARD_CATALOG := preload("res://scripts/domain/minesweeper/MinesweeperBoardCatalog.gd")

const _STAT_PRESSURE := "pressure"
const _CONDITION_SEQUELA := "sequela"

var _game_state: Object = null
var _identity_issuer: Object = null
var _desktop_identity_context: Variant = {}


func configure(game_state: Object, identity_issuer: Object, desktop_identity_context: Variant) -> Dictionary:
	if game_state == null or not game_state.has_method("get_stat"):
		return _fail(&"invalid_game_state", "game_state must expose get_stat", {})
	if identity_issuer == null or not identity_issuer.has_method("issue"):
		return _fail(&"invalid_identity_issuer", "identity_issuer must expose issue", {})
	var context_shape: Dictionary
	if desktop_identity_context is Callable:
		context_shape = {"ok": desktop_identity_context.is_valid() and desktop_identity_context.get_argument_count() == 0}
	elif desktop_identity_context is Dictionary:
		context_shape = _exact_keys(desktop_identity_context,
			["run_id", "branch_id", "desktop_timeline_generation", "causal_day_instance"],
			&"invalid_desktop_identity_context")
	else:
		context_shape = _fail(&"invalid_desktop_identity_context", "", {})
	if not context_shape.get("ok", false):
		return context_shape
	if _game_state != null or _identity_issuer != null:
		if _game_state != game_state or _identity_issuer != identity_issuer \
				or _desktop_identity_context != desktop_identity_context:
			return _fail(&"port_already_configured", "a configured port never adopts a replacement owner", {})
		return {"ok": true, "code": &"ok", "value": {"already_configured": true}, "receipt": {}}
	_game_state = game_state
	_identity_issuer = identity_issuer
	if desktop_identity_context is Dictionary: desktop_identity_context.make_read_only()
	_desktop_identity_context = desktop_identity_context
	return {"ok": true, "code": &"ok", "value": {"already_configured": false}, "receipt": {}}


func guard_external(_operation_id: StringName) -> Dictionary:
	var ready := _require_configured()
	if not ready.get("ok", false):
		return ready
	if _desktop_identity_context is Callable:
		var session: Dictionary = _game_state.validate_live_session(_game_state.capture_live_session().value)
		if not session.get("ok", false): return session
	return {"ok": true, "code": &"ok", "value": {}, "receipt": {}}


func capture() -> Dictionary:
	var ready := _require_configured()
	if not ready.get("ok", false):
		return ready
	var captured_identity := _capture_identity()
	if not captured_identity.get("ok", false): return captured_identity
	var identity_context: Dictionary = captured_identity.value
	var rounds_left: int = int(_game_state.minesweeper_rounds_left)
	var round_floor: int = int(_game_state.minesweeper_round_floor)
	var causal_day_instance: String = str(identity_context["causal_day_instance"])
	var next_ordinal := _next_app_round_ordinal(causal_day_instance)
	var eligible: bool = rounds_left > round_floor and next_ordinal >= 1 and next_ordinal <= 5
	return {"ok": true, "code": &"ok", "value": {
		"run_id": str(identity_context["run_id"]),
		"branch_id": str(identity_context["branch_id"]),
		"desktop_timeline_generation": int(identity_context["desktop_timeline_generation"]),
		"causal_day_instance": causal_day_instance, "next_app_round_ordinal": next_ordinal,
		"eligible": eligible, "rounds_left": rounds_left,
		"day": int(_game_state.day),
		"pressure": _game_state.get_stat(_STAT_PRESSURE),
		"carried_sequela": (_game_state.condition_effects_today as Array).has(_CONDITION_SEQUELA),
	}, "receipt": {}}


func get_generation_capabilities() -> Dictionary:
	var ready := _require_configured()
	if not ready.ok: return ready
	return _CAPABILITY_RULES.resolve_owned(_game_state.inventory)


func prepare_spec(difficulty_id: String, transaction_id: String,
		transaction_issuer_receipt: Dictionary) -> Dictionary:
	var ready := _require_configured()
	if not ready.get("ok", false):
		return ready
	var catalog_result: Dictionary = _BOARD_CATALOG.lookup("desktop_app", difficulty_id)
	if not catalog_result.get("ok", false):
		return catalog_result
	if typeof(transaction_issuer_receipt) != TYPE_DICTIONARY:
		return _fail(&"invalid_transaction_issuer_receipt", "", {})
	var captured := _capture_identity()
	if not captured.get("ok", false):
		return captured
	var source: Dictionary = captured.value
	var day_instance := str(source.causal_day_instance)
	var identity := {
		"run_id": str(source.run_id), "branch_id": str(source.branch_id),
		"desktop_timeline_generation": int(source.desktop_timeline_generation),
		"causal_day_instance": day_instance, "app_round_ordinal": _next_app_round_ordinal(day_instance),
	}
	var dimensions: Dictionary = catalog_result["value"]
	var owned := _CAPABILITY_RULES.resolve_owned(_game_state.inventory)
	if not owned.get("ok", false):
		return owned
	var pressure: int = _game_state.get_stat(_STAT_PRESSURE)
	var penalty_points_today: int = int(_game_state.penalty_points_today)
	var spec_inputs := _CAPABILITY_RULES.build_spec_inputs((owned["value"] as Dictionary), pressure,
		penalty_points_today)
	if not spec_inputs.get("ok", false):
		return spec_inputs
	var inputs: Dictionary = spec_inputs["value"]

	var board_token := _mint(&"board_id", "board_token")
	if not board_token.get("ok", false):
		return board_token
	var placement_nonce := _mint(&"placement_nonce", "placement_nonce")
	if not placement_nonce.get("ok", false):
		return placement_nonce
	var debug_nonce := _mint(&"debug_nonce", "debug_nonce")
	if not debug_nonce.get("ok", false):
		return debug_nonce
	var explosion_nonce := _mint(&"explosion_nonce", "explosion_nonce")
	if not explosion_nonce.get("ok", false):
		return explosion_nonce

	var requested_mine_count: int = int(dimensions["base_mine_count"]) + int(inputs["effective_extra_mines"])
	var spec := {
		"schema_version": 1, "board_kind": "desktop", "board_token": board_token["value"]["token"],
		"board_token_receipt_id": board_token["value"]["receipt_id"], "difficulty_id": difficulty_id,
		"width": int(dimensions["width"]), "height": int(dimensions["height"]),
		"base_mine_count": int(dimensions["base_mine_count"]), "pressure": pressure,
		"penalty_points_today": penalty_points_today, "raw_extra_mines": int(inputs["raw_extra_mines"]),
		"requested_mine_count": requested_mine_count, "capability_ids": inputs["capability_ids"],
		"placement_stream_id": "minesweeper_placement_v1", "placement_nonce": placement_nonce["value"]["token"],
		"placement_nonce_receipt_id": placement_nonce["value"]["receipt_id"],
		"debug_stream_id": "minesweeper_debug_v1", "debug_nonce": debug_nonce["value"]["token"],
		"debug_nonce_receipt_id": debug_nonce["value"]["receipt_id"],
		"explosion_stream_id": "minesweeper_explosion_v1", "explosion_nonce": explosion_nonce["value"]["token"],
		"explosion_nonce_receipt_id": explosion_nonce["value"]["receipt_id"],
		"generator_version": "dwm_generator_v1", "verifier_version": "visible_deduction_v1",
	}
	var validated := _BOARD_SCHEMA.check_spec(spec)
	if not validated.get("ok", false):
		return validated
	return {"ok": true, "code": &"ok",
		"value": {"identity": identity, "spec": spec}, "receipt": {}}


func consume_first_reveal_allowance() -> void:
	_game_state.minesweeper_rounds_left -= 1


func adopt_selected_difficulty(difficulty: String) -> void:
	_game_state.minesweeper_selected_difficulty = difficulty


func _mint(purpose: StringName, label: String) -> Dictionary:
	var issued: Dictionary = _identity_issuer.call(&"issue_deferred", purpose) \
		if _identity_issuer.has_method("issue_deferred") else _identity_issuer.call(&"issue", purpose)
	if not issued.get("ok", false):
		return issued
	var value: Dictionary = issued["value"]
	var receipt: Dictionary = value["issuer_receipt"]
	return {"ok": true, "code": &"ok",
		"value": {"token": str(value["token"]), "receipt_id": str(receipt["receipt_id"])}, "receipt": {}}


func _require_configured() -> Dictionary:
	if _game_state == null or _identity_issuer == null:
		return _fail(&"port_not_configured", "GameStateDesktopBoardPort.configure() was never called", {})
	return {"ok": true}


func _exact_keys(value: Dictionary, expected: Array, code: StringName) -> Dictionary:
	if value.size() != expected.size():
		return _fail(code, "expected %d members, saw %d" % [expected.size(), value.size()], {"size": value.size()})
	for key: String in expected:
		if not value.has(key):
			return _fail(code, "missing member: %s" % key, {"missing": key})
	return {"ok": true}


func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}


func _next_app_round_ordinal(_causal_day_instance: String) -> int:
	return int(_game_state.minesweeper_app_rounds_finished_today) + 1


func _capture_identity() -> Dictionary:
	var captured: Variant = _desktop_identity_context.call() if _desktop_identity_context is Callable \
		else {"ok": true, "value": _desktop_identity_context}
	if not captured is Dictionary or not captured.get("ok", false) or not captured.get("value") is Dictionary:
		return captured if captured is Dictionary else _fail(&"invalid_desktop_identity_context", "", {})
	var shaped := _exact_keys(captured.value,
		["run_id", "branch_id", "desktop_timeline_generation", "causal_day_instance"], &"invalid_desktop_identity_context")
	return captured if shaped.get("ok", false) else shaped


func get_selected_difficulty() -> String:
	return str(_game_state.minesweeper_selected_difficulty) if _game_state != null else "beginner"

