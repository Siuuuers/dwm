extends RefCounted

const _REGISTER_QUERY := preload("res://scripts/application/minesweeper/MinesweeperRegisterQuery.gd")
const _CATALOG := preload("res://scripts/domain/minesweeper/MinesweeperBoardCatalog.gd")
const _BOARD_STATE := preload("res://scripts/domain/minesweeper/DesktopBoardState.gd")
const _REDUCER := preload("res://scripts/domain/minesweeper/MinesweeperBoardReducer.gd")
const _CANONICAL_JSON := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const _GENERATION_PORT_METHODS: Array[String] = ["materialize", "begin_search", "run_search_slice"]
const _ISSUER_METHODS: Array[String] = ["verify_issued"]
const _FIRST_REVEAL_REQUEST_KEYS: Array[String] = [
	"transaction_id", "transaction_issuer_receipt", "expected_identity", "expected_revision",
	"difficulty_id", "cell_index",
]
const _DEBUG_BEGIN_REQUEST_KEYS: Array[String] = [
	"transaction_id", "transaction_issuer_receipt", "expected_identity", "expected_revision",
	"difficulty_id",
]
const _GENERIC_REQUEST_KEYS: Array[String] = [
	"transaction_id", "transaction_issuer_receipt", "expected_identity", "expected_revision",
]
const _CELL_REQUEST_KEYS: Array[String] = [
	"transaction_id", "transaction_issuer_receipt", "expected_identity", "expected_revision", "cell_index",
]
const _FLAG_REQUEST_KEYS: Array[String] = [
	"transaction_id", "transaction_issuer_receipt", "expected_identity", "expected_revision",
	"cell_index", "flagged",
]
const _SCENE_STATE_METHODS: Array[String] = ["guard_external", "capture", "prepare_spec",
	"consume_first_reveal_allowance", "adopt_selected_difficulty"]

var _debug_pending: Dictionary = {}
var _configuration_pending: Dictionary = {}
var _paid_reveal_pending: Dictionary = {}
var _board_state: _BOARD_STATE
var _state_port: Object = null
var _generation_port: Object = null
var _identity_issuer: Object = null
var _profile_enabled := OS.get_environment("DWM_CONSEQUENCE_PROFILE") == "1"
var _scene_completion_owner: Object



func configure_scene(board_state: _BOARD_STATE, state_port: Object, generation_port: Object, identity_issuer: Object) -> Dictionary:
	if state_port == null or not _has_all_methods(state_port, _SCENE_STATE_METHODS):
		return _fail(&"invalid_state_port", "scene board state methods are required", {})
	if generation_port == null or not _has_all_methods(generation_port, _GENERATION_PORT_METHODS):
		return _fail(&"invalid_generation_port", "an exact generation-port capability is required", {})
	if identity_issuer == null or not _has_all_methods(identity_issuer, _ISSUER_METHODS):
		return _fail(&"invalid_identity_issuer", "an exact identity-issuer capability is required", {})
	if _state_port != null:
		if _board_state != board_state or _state_port != state_port or _generation_port != generation_port or _identity_issuer != identity_issuer:
			return _fail(&"minesweeper_round_coordinator_already_configured",
				"a configured coordinator never adopts a replacement owner", {})
		return {"ok": true, "code": &"ok", "value": {"already_configured": true}, "receipt": {}}
	_board_state = board_state
	_state_port = state_port
	_generation_port = generation_port
	_identity_issuer = identity_issuer
	return {"ok": true, "code": &"ok", "value": {"already_configured": false}, "receipt": {}}


func configure_scene_completion(owner: Object) -> Dictionary:
	if not is_instance_valid(owner) or not owner.has_method("commit_scene_round_completion"):
		return _fail(&"invalid_scene_completion_owner", "", {})
	if _scene_completion_owner != null and _scene_completion_owner != owner:
		return _fail(&"scene_completion_owner_conflict", "", {})
	_scene_completion_owner = owner
	return {"ok": true}


func scene_round_completion_active() -> bool:
	return is_instance_valid(_scene_completion_owner) and _scene_completion_owner.scene_round_completion_active()


func complete_round(request: Dictionary) -> Dictionary:
	if not scene_round_completion_active():
		return _fail(&"consequence_port_not_configured", "Scene completion requires a live run", {})
	return _scene_completion_owner.commit_scene_round_completion(request)


func get_entry_context(difficulty_id: String) -> Dictionary:
	var ready := _ensure_ready()
	if not ready.is_empty():
		return ready
	if difficulty_id.strip_edges().is_empty():
		return _fail(&"invalid_difficulty_id", "difficulty_id must be nonblank", {})
	var state_captured: Dictionary = _board_state.read_state()
	var revision: int = state_captured["revision"]
	if state_captured["phase"] not in ["NONE", "UNPAID_UNSTARTED"]:
		return {"ok": true, "code": &"ok", "value": {
			"identity": null, "revision": revision, "difficulty_id": difficulty_id, "eligible": false,
		}, "receipt": {}}
	var port_captured: Dictionary = _state_port.call(&"capture")
	if not port_captured.get("ok", false):
		return port_captured
	var facts: Dictionary = port_captured["value"]
	var ordinal: int = int(facts["next_app_round_ordinal"])
	var eligible: bool = bool(facts["eligible"]) and ordinal >= 1 and ordinal <= 5
	var identity: Variant = null
	if ordinal >= 1 and ordinal <= 5:
		identity = {
			"run_id": str(facts["run_id"]), "branch_id": str(facts["branch_id"]),
			"desktop_timeline_generation": int(facts["desktop_timeline_generation"]),
			"causal_day_instance": str(facts["causal_day_instance"]), "app_round_ordinal": ordinal,
		}
	if identity is Dictionary: identity.make_read_only()
	return {"ok": true, "code": &"ok", "value": {
		"identity": identity, "revision": revision, "difficulty_id": difficulty_id, "eligible": eligible,
	}, "receipt": {}}


func get_preparation_context() -> Dictionary:
	var ready := _ensure_ready()
	if not ready.is_empty(): return ready
	var header := _board_state.preparation_header()
	if header.phase not in ["NONE", "UNPAID_UNSTARTED", "PAID_UNSTARTED", "PREPARING"]:
		return {"ok": true, "value": {"action": "none", "difficulty_id": _selected_difficulty(),
			"identity": null, "revision": int(header.revision)}}
	var difficulty: String = header.difficulty_id if header.has("difficulty_id") else _selected_difficulty()
	var context := {"action": "none", "difficulty_id": difficulty, "identity": header.get("identity"), "revision": int(header.revision)}
	if not _guard(&"prepare_board").is_empty(): return {"ok": true, "value": context}
	if not _debug_pending.is_empty() and _debug_pending.source == _debug_source():
		if _board_state.read_state() != _debug_pending.before: return _fail(&"debug_retry_source_changed", "", {})
		context.action = _debug_pending.action
		context.identity = _debug_pending.candidate.identity_after
		context.difficulty_id = _debug_pending.get("difficulty_id", difficulty)
		return {"ok": true, "value": context}
	if header.phase == "PREPARING":
		context.action = "slice"
	elif header.phase == "PAID_UNSTARTED":
		if header.forced_no_guess: context.action = "begin"
	elif header.phase in ["NONE", "UNPAID_UNSTARTED"] and _state_port.has_method("get_generation_capabilities"):
		var capabilities: Dictionary = _state_port.call(&"get_generation_capabilities")
		if not capabilities.get("ok", false): return capabilities
		if capabilities.value.capability_ids.has("forced_no_guess"):
			var entry := get_entry_context(difficulty)
			if not entry.ok: return entry
			if entry.value.eligible:
				context.action = "begin"
				context.identity = entry.value.identity
	return {"ok": true, "value": context}


func begin_debug_preparation(request: Dictionary) -> Dictionary:
	var guard := _guard(&"begin_debug_preparation")
	if not guard.is_empty(): return guard
	var shape := _exact_keys(request, _DEBUG_BEGIN_REQUEST_KEYS, &"invalid_request")
	if not shape.ok: return shape
	var transaction_id := str(request.transaction_id)
	var ledger_hit := _ledger_lookup(request, transaction_id)
	if ledger_hit.has("result"): return ledger_hit.result
	var retry := _retry_debug_preparation(ledger_hit.fingerprint)
	if not retry.is_empty(): return retry
	var verify := _verify_transaction(transaction_id, request.transaction_issuer_receipt)
	if not verify.ok: return verify
	var captured := _board_state.read_state()
	if captured.phase not in ["NONE", "UNPAID_UNSTARTED", "PAID_UNSTARTED"]:
		return _fail(&"debug_candidate_requires_none_phase", "", {"phase": captured.phase})
	if int(request.expected_revision) != int(captured.revision): return _fail(&"stale_revision", "", {})
	var identity: Dictionary
	var spec: Dictionary
	if captured.phase == "PAID_UNSTARTED":
		identity = captured.identity
		spec = captured.candidate.spec
		if str(request.difficulty_id) != str(spec.difficulty_id): return _fail(&"difficulty_mismatch", "", {})
	else:
		var entry := get_entry_context(str(request.difficulty_id))
		if not entry.ok: return entry
		if not entry.value.eligible or entry.value.identity == null: return _fail(&"not_eligible", "", {})
		identity = entry.value.identity
		if request.expected_identity != identity: return _fail(&"identity_mismatch", "", {})
		var prepared_spec: Dictionary = _state_port.call(&"prepare_spec", str(request.difficulty_id), transaction_id, request.transaction_issuer_receipt)
		if not prepared_spec.ok: return prepared_spec
		spec = prepared_spec.value.spec
	if request.expected_identity != identity: return _fail(&"identity_mismatch", "", {})
	if not spec.capability_ids.has("forced_no_guess"): return _fail(&"debug_capability_required", "", {})
	var begun: Dictionary = _generation_port.call(&"begin_search", spec)
	if not begun.ok: return begun
	var prepared := _board_state.prepare_debug_candidate({"transaction_id": transaction_id,
		"identity": identity, "expected_revision": int(request.expected_revision), "spec": spec,
		"request_fingerprint": ledger_hit.fingerprint}, {"frontier": begun.value.frontier})
	if not prepared.ok: return prepared
	return _commit_debug_preparation("begin", str(request.difficulty_id), captured, prepared.value.candidate)


func run_debug_preparation_slice(request: Dictionary) -> Dictionary:
	var guard := _guard(&"run_debug_preparation_slice")
	if not guard.is_empty(): return guard
	var shape := _exact_keys(request, _GENERIC_REQUEST_KEYS, &"invalid_request")
	if not shape.ok: return shape
	var transaction_id := str(request.transaction_id)
	var ledger_hit := _ledger_lookup(request, transaction_id)
	if ledger_hit.has("result"): return ledger_hit.result
	var retry := _retry_debug_preparation(ledger_hit.fingerprint)
	if not retry.is_empty(): return retry
	var verify := _verify_transaction(transaction_id, request.transaction_issuer_receipt)
	if not verify.ok: return verify
	var captured := _board_state.read_state()
	if captured.phase != "PREPARING": return _fail(&"debug_slice_requires_preparing_phase", "", {"phase": captured.phase})
	if int(request.expected_revision) != int(captured.revision): return _fail(&"stale_revision", "", {})
	if request.expected_identity != captured.identity: return _fail(&"identity_mismatch", "", {})
	var advanced: Dictionary = _generation_port.call(&"run_search_slice", captured.candidate.frontier)
	if not advanced.ok: return advanced
	var prepared := _board_state.prepare_debug_slice({"transaction_id": transaction_id,
		"identity": captured.identity, "expected_revision": int(request.expected_revision),
		"request_fingerprint": ledger_hit.fingerprint}, advanced.value)
	if not prepared.ok: return prepared
	return _commit_debug_preparation("slice", str(captured.candidate.spec.difficulty_id), captured, prepared.value.candidate)


func _debug_source() -> Dictionary:
	var captured: Dictionary = _state_port.call(&"capture")
	if not captured.get("ok", false): return {}
	var source: Dictionary = {}
	for key: String in ["run_id", "branch_id", "desktop_timeline_generation", "causal_day_instance"]:
		source[key] = captured.value.get(key)
	return source


func _retry_debug_preparation(fingerprint: String) -> Dictionary:
	if _debug_pending.is_empty(): return {}
	if _debug_pending.source != _debug_source():
		_debug_pending.clear()
		return {}
	if fingerprint != _debug_pending.candidate.request_fingerprint or _board_state.read_state() != _debug_pending.before:
		return _fail(&"debug_retry_required", "The exact prepared write must be retried", {})
	var result := _commit_cost_free_candidate(_debug_pending.candidate)
	if result.get("ok", false): _debug_pending.clear()
	return result


func _commit_debug_preparation(action: String, difficulty: String,
		before: Dictionary, candidate: Dictionary) -> Dictionary:
	_debug_pending = {"action": action,
		"difficulty_id": difficulty, "before": before,
		"source": _debug_source(), "candidate": candidate}
	return _retry_debug_preparation(candidate.request_fingerprint)


func reveal(request: Dictionary) -> Dictionary:
	var guard := _guard(&"reveal")
	if not guard.is_empty():
		return guard
	if request.has("difficulty_id"):
		var state := _board_state.read_state()
		if state.phase in ["PAID_UNSTARTED", "PREPARED_UNSTARTED"] and _round_is_paid(state):
			return _paid_shell_reveal(request)
		return _first_reveal(request)
	return _routine_command(request, &"reveal")


func set_flag(request: Dictionary) -> Dictionary:
	var guard := _guard(&"set_flag")
	if not guard.is_empty():
		return guard
	if _board_state.read_state().phase in ["NONE", "UNPAID_UNSTARTED", "PAID_UNSTARTED", "PREPARED_UNSTARTED"]:
		return _shell_flag(request)
	return _routine_command(request, &"set_flag")


func chord(request: Dictionary) -> Dictionary:
	var guard := _guard(&"chord")
	if not guard.is_empty():
		return guard
	return _routine_command(request, &"chord")


func suspend(request: Dictionary) -> Dictionary:
	var guard := _guard(&"suspend")
	if not guard.is_empty():
		return guard
	return _visibility_command(request, false)


func resume(request: Dictionary) -> Dictionary:
	var guard := _guard(&"resume")
	if not guard.is_empty():
		return guard
	return _visibility_command(request, true)


func get_active_board_token() -> RefCounted:
	return _board_state.active_board_token if _ensure_ready().is_empty() else null


func read_state() -> Dictionary:
	var ready := _ensure_ready()
	if not ready.is_empty():
		return ready
	return {"ok": true, "code": &"ok", "value": _board_state.read_state(), "receipt": {}}


var bench_routine:Array=[]

func _routine_command(request: Dictionary, kind: StringName) -> Dictionary:
	var t0:=Time.get_ticks_usec()
	var keys: Array[String] = _FLAG_REQUEST_KEYS if kind == &"set_flag" else _CELL_REQUEST_KEYS
	var shape := _exact_keys(request, keys, &"invalid_request")
	if not shape.get("ok", false):
		return shape
	var transaction_id := str(request["transaction_id"])
	var t1:=Time.get_ticks_usec()
	var ledger_hit := _ledger_lookup(request, transaction_id)
	if ledger_hit.has("result"):
		return ledger_hit["result"]
	var fingerprint: String = ledger_hit["fingerprint"]

	var t2:=Time.get_ticks_usec()
	var verify := _verify_transaction(transaction_id, request["transaction_issuer_receipt"])
	if not verify.get("ok", false):
		return verify
	var t3:=Time.get_ticks_usec()
	var captured: Dictionary = _board_state.read_state()
	if captured["phase"] != "ACTIVE_VISIBLE":
		return _fail(&"board_command_requires_active_visible_phase", "", {"phase": captured["phase"]})
	if int(request["expected_revision"]) != int(captured["revision"]):
		return _fail(&"stale_revision", "", {})
	if request["expected_identity"] != captured["identity"]:
		return _fail(&"identity_mismatch", "", {})

	var live_board: Dictionary = ((captured["board"] as Dictionary)["board"] as Dictionary)
	var cell_index := int(request["cell_index"])
	var t4:=Time.get_ticks_usec()
	var reduced: Dictionary
	match kind:
		&"reveal":
			reduced = _REDUCER.reveal(live_board, cell_index, transaction_id)
		&"set_flag":
			reduced = _REDUCER.set_flag(live_board, cell_index, bool(request["flagged"]), transaction_id)
		&"chord":
			reduced = _REDUCER.chord(live_board, cell_index, transaction_id)
		_:
			return _fail(&"invalid_board_command_kind", "", {})
	var t5:=Time.get_ticks_usec()
	if not reduced.get("ok", false):
		return reduced
	var reduced_board: Dictionary = (reduced["value"] as Dictionary)["board"]

	var board_input := {
		"transaction_id": transaction_id, "identity": captured["identity"],
		"expected_revision": int(request["expected_revision"]), "kind": kind, "cell_index": cell_index,
		"request_fingerprint": fingerprint,
	}
	if kind == &"set_flag":
		board_input["flagged"] = bool(request["flagged"])
	var t6:=Time.get_ticks_usec()
	var answer:=_board_state.apply_board_command(board_input, reduced_board, true)
	bench_routine=[t1-t0,t2-t1,t3-t2,t4-t3,t5-t4,t6-t5,Time.get_ticks_usec()-t6]
	return answer


func _visibility_command(request: Dictionary, visible: bool) -> Dictionary:
	var shape := _exact_keys(request, _GENERIC_REQUEST_KEYS, &"invalid_request")
	if not shape.get("ok", false):
		return shape
	var transaction_id := str(request["transaction_id"])
	var ledger_hit := _ledger_lookup(request, transaction_id)
	if ledger_hit.has("result"):
		return ledger_hit["result"]
	var fingerprint: String = ledger_hit["fingerprint"]

	var verify := _verify_transaction(transaction_id, request["transaction_issuer_receipt"])
	if not verify.get("ok", false):
		return verify
	var captured: Dictionary = _board_state.read_state()
	var required_phase := "ACTIVE_VISIBLE" if not visible else "ACTIVE_SUSPENDED"
	if captured["phase"] != required_phase:
		return _fail(&"visibility_requires_active_phase", "", {"phase": captured["phase"]})
	if int(request["expected_revision"]) != int(captured["revision"]):
		return _fail(&"stale_revision", "", {})
	if request["expected_identity"] != captured["identity"]:
		return _fail(&"identity_mismatch", "", {})

	var board_input := {
		"transaction_id": transaction_id, "identity": captured["identity"],
		"expected_revision": int(request["expected_revision"]), "request_fingerprint": fingerprint,
	}
	var prepared := _board_state.prepare_visibility(board_input, visible)
	if not prepared.get("ok", false):
		return prepared
	return _board_state.commit((prepared["value"] as Dictionary)["candidate"])


func _ensure_ready() -> Dictionary:
	if _state_port == null or _generation_port == null or _identity_issuer == null:
		return _fail(&"NOT_CONFIGURED", "the Scene board coordinator has not been configured", {})
	return {}


func _guard(operation_id: StringName) -> Dictionary:
	var ready := _ensure_ready()
	if not ready.is_empty():
		return ready
	var guarded: Dictionary = _state_port.call(&"guard_external", operation_id)
	if not guarded.get("ok", false):
		return guarded
	return {}


func _ledger_lookup(request: Dictionary, transaction_id: String) -> Dictionary:
	return _board_state.lookup_command_receipt(transaction_id, _fingerprint(request))


func _verify_transaction(transaction_id: String, transaction_issuer_receipt: Dictionary) -> Dictionary:
	if typeof(transaction_issuer_receipt) != TYPE_DICTIONARY:
		return _fail(&"invalid_transaction_issuer_receipt", "", {})
	var verified: Dictionary = _identity_issuer.call(&"verify_issued", transaction_issuer_receipt, &"transaction_id")
	if not verified.get("ok", false):
		return verified
	var receipt: Dictionary = (verified["value"] as Dictionary)["receipt"]
	if str(receipt.get("token", "")) != transaction_id:
		return _fail(&"transaction_id_receipt_mismatch", "", {})
	return {"ok": true}


func _fingerprint(request: Dictionary) -> String:
	var canonical := _CANONICAL_JSON.stringify(request)
	if not canonical.get("ok", false):
		return ""
	return String(canonical["value"]).sha256_text()


func _consequence_profile_start(scope: String) -> Dictionary:
	if not _profile_enabled: return {}
	return {"scope": scope, "_started_us": Time.get_ticks_usec()}


static func _consequence_profile_phase(profile: Dictionary, phase: String, started_us: int) -> int:
	if profile.is_empty(): return 0
	var now := Time.get_ticks_usec()
	profile[phase] = now - started_us
	return now


static func _consequence_profile_result(profile: Dictionary, result: Dictionary) -> Dictionary:
	if not profile.is_empty():
		profile["elapsed_us"] = Time.get_ticks_usec() - int(profile["_started_us"])
		profile.erase("_started_us")
		profile["ok"] = bool(result.get("ok", false))
		if not profile["ok"]: profile["code"] = str(result.get("code", ""))
		print("DWM_CONSEQUENCE_PROFILE " + JSON.stringify(profile))
	return result


func _exact_keys(value: Dictionary, expected: Array, code: StringName) -> Dictionary:
	if value.size() != expected.size():
		return _fail(code, "expected %d members, saw %d" % [expected.size(), value.size()], {"size": value.size()})
	for key: String in expected:
		if not value.has(key):
			return _fail(code, "missing member: %s" % key, {"missing": key})
	return {"ok": true}


static func _has_all_methods(target: Object, methods: Array[String]) -> bool:
	for method: String in methods:
		if not target.has_method(method):
			return false
	return true


func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}


func get_configuration_context() -> Dictionary:
	var ready := _ensure_ready()
	if not ready.is_empty(): return ready
	var state := _board_state.read_state()
	var difficulty := _selected_difficulty()
	if state.candidate is Dictionary:
		difficulty = str(state.candidate.spec.difficulty_id) if state.candidate.has("spec") else str(state.candidate.difficulty_id)
	elif state.board is Dictionary:
		if state.board.has("spec"):
			difficulty = str(state.board.spec.difficulty_id)
		elif state.board.paid_start_receipt.has("difficulty_id"):
			difficulty = str(state.board.paid_start_receipt.difficulty_id)
		else:
			var retained: Variant = _REGISTER_QUERY._journal_difficulty(state, state.board)
			if retained == null: return _fail(&"paid_difficulty_unavailable", "", {})
			difficulty = str(retained)
	var available := _guard(&"configure_board").is_empty()
	var phase: String = state.phase
	var settled := _board_state.has_settled_inspection()
	available = available and phase in ["NONE", "UNPAID_UNSTARTED", "PAID_UNSTARTED", "PREPARED_UNSTARTED", "ACTIVE_VISIBLE"]
	if phase == "ACTIVE_VISIBLE" and bool(state.board.board.terminal) and not settled: available = false
	return {"ok": true, "value": {"phase": phase, "identity": state.identity,
		"revision": int(state.revision), "difficulty_id": difficulty,
		"difficulty_enabled": ["beginner", "intermediate", "expert"] if available else [],
		"new_board_enabled": available and phase == "ACTIVE_VISIBLE",
		"settled_inspection": settled}}


func select_difficulty(request: Dictionary) -> Dictionary:
	return _configure_board(request, false)


func replace_board(request: Dictionary) -> Dictionary:
	return _configure_board(request, true)


func _selected_difficulty() -> String:
	return str(_state_port.call(&"get_selected_difficulty")) if _state_port.has_method("get_selected_difficulty") else "beginner"


func _configure_board(request: Dictionary, replace: bool) -> Dictionary:
	var guard := _guard(&"configure_board")
	if not guard.is_empty(): return guard
	var shape := _exact_keys(request, _DEBUG_BEGIN_REQUEST_KEYS, &"invalid_request")
	if not shape.ok: return shape
	var prior := _ledger_lookup(request, str(request.transaction_id))
	if prior.has("result"): return prior.result
	var context := get_configuration_context()
	if not context.ok: return context
	var facts: Dictionary = context.value
	if int(request.expected_revision) != int(facts.revision): return _fail(&"stale_revision", "", {})
	if request.expected_identity != facts.identity: return _fail(&"identity_mismatch", "", {})
	if facts.settled_inspection:
		if not facts.new_board_enabled or str(request.difficulty_id) not in facts.difficulty_enabled:
			return _fail(&"board_configuration_unavailable", "", {})
	elif not facts.difficulty_enabled.has(str(request.difficulty_id)): return _fail(&"board_configuration_unavailable", "", {})
	if replace and str(request.difficulty_id) != str(facts.difficulty_id): return _fail(&"difficulty_mismatch", "", {})
	if (replace and facts.phase != "ACTIVE_VISIBLE") or (not replace and str(request.difficulty_id) == str(facts.difficulty_id)):
		return {"ok": true, "code": &"board_configuration_unchanged", "value": {"unchanged": true, "revision": facts.revision}}
	var verified := _verify_transaction(str(request.transaction_id), request.transaction_issuer_receipt)
	if not verified.ok: return verified
	var before := _board_state.read_state()
	var captured: Dictionary = _state_port.call(&"capture")
	if not captured.ok: return captured
	var scope: Dictionary = {}
	for key: String in ["run_id", "branch_id", "desktop_timeline_generation", "causal_day_instance"]:
		scope[key] = captured.value.get(key)
	var fingerprint: String = prior.fingerprint
	if not _configuration_pending.is_empty():
		var original: Dictionary = _configuration_pending.board
		var same_board := is_same(original, before) or _fingerprint(original) == _fingerprint(before)
		if _configuration_pending.scope != scope or not same_board:
			_configuration_pending.clear()
	var candidate: Dictionary
	if not _configuration_pending.is_empty():
		if str(_configuration_pending.fingerprint) != fingerprint: return _fail(&"configuration_retry_required", "Retry the same board replacement", {})
		candidate = _configuration_pending.candidate
	else:
		var input := {"transaction_id": str(request.transaction_id), "identity": before.identity,
			"expected_revision": int(request.expected_revision), "request_fingerprint": fingerprint}
		var prepared: Dictionary
		if facts.settled_inspection:
			prepared = _board_state.prepare_dismiss_inspection(input)
		elif not _round_is_paid(before):
			prepared = _board_state.prepare_unpaid_shell(input, str(request.difficulty_id), {"flagged_indices": [], "actions": []})
		else:
			var spec: Dictionary = _state_port.call(&"prepare_spec", str(request.difficulty_id), str(request.transaction_id), request.transaction_issuer_receipt)
			if not spec.ok: return spec
			prepared = _board_state.prepare_paid_replacement(input, spec.value.spec)
		if not prepared.ok: return prepared
		candidate = prepared.value.candidate
		candidate["result_override"] = {"ok": true, "code": &"board_configuration_committed", "value": {"revision": int(before.revision) + 1}}
		_configuration_pending = {"board": before, "scope": scope, "fingerprint": fingerprint, "candidate": candidate}
	var committed := _commit_cost_free_candidate(candidate, str(request.difficulty_id))
	if committed.ok: _configuration_pending.clear()
	return committed


func _shell_flag(request: Dictionary) -> Dictionary:
	var shape := _exact_keys(request, _FLAG_REQUEST_KEYS, &"invalid_request")
	if not shape.ok: return shape
	var prior := _ledger_lookup(request, str(request.transaction_id))
	if prior.has("result"): return prior.result
	var verified := _verify_transaction(str(request.transaction_id), request.transaction_issuer_receipt)
	if not verified.ok: return verified
	var state := _board_state.read_state()
	if int(request.expected_revision) != int(state.revision): return _fail(&"stale_revision", "", {})
	if request.expected_identity != state.identity: return _fail(&"identity_mismatch", "", {})
	if typeof(request.cell_index) != TYPE_INT or typeof(request.flagged) != TYPE_BOOL: return _fail(&"invalid_request", "", {})
	if state.phase == "PREPARED_UNSTARTED":
		return _fail(&"minesweeper_action_not_available", "", {})
	var context := get_configuration_context()
	if not context.ok: return context
	if context.value.difficulty_enabled.is_empty(): return _fail(&"board_configuration_unavailable", "", {})
	var dimensions := _CATALOG.lookup("desktop_app", str(context.value.difficulty_id))
	if not dimensions.ok: return dimensions
	var width: int = int(state.candidate.spec.width) if state.candidate is Dictionary and state.candidate.has("spec") else int(dimensions.value.width)
	var height: int = int(state.candidate.spec.height) if state.candidate is Dictionary and state.candidate.has("spec") else int(dimensions.value.height)
	var reduced := _REDUCER.set_shell_flag(_board_state.read_shell(), width, height, int(request.cell_index), bool(request.flagged), str(request.transaction_id))
	if not reduced.ok: return reduced
	var input := {"transaction_id": str(request.transaction_id), "identity": state.identity,
		"expected_revision": int(request.expected_revision), "request_fingerprint": str(prior.fingerprint)}
	var prepared: Dictionary = _board_state.prepare_unpaid_shell(input, str(context.value.difficulty_id), reduced.value.shell) if state.phase == "NONE" else _board_state.prepare_shell_flag(input, reduced.value.shell)
	if not prepared.ok: return prepared
	prepared.value.candidate["result_override"] = {"ok": true, "code": &"shell_flag_committed", "value": {"revision": int(state.revision) + 1}}
	return _commit_cost_free_candidate(prepared.value.candidate)


func _paid_shell_reveal(request: Dictionary) -> Dictionary:
	var shape := _exact_keys(request, _FIRST_REVEAL_REQUEST_KEYS, &"invalid_request")
	if not shape.ok: return shape
	var prior := _ledger_lookup(request, str(request.transaction_id))
	if prior.has("result"): return prior.result
	var verified := _verify_transaction(str(request.transaction_id), request.transaction_issuer_receipt)
	if not verified.ok: return verified
	var state := _board_state.read_state()
	if int(request.expected_revision) != int(state.revision): return _fail(&"stale_revision", "", {})
	if request.expected_identity != state.identity: return _fail(&"identity_mismatch", "", {})
	var fingerprint: String = str(prior.fingerprint)
	if not _paid_reveal_pending.is_empty() and _paid_reveal_pending.before != state: _paid_reveal_pending.clear()
	if not _paid_reveal_pending.is_empty():
		if str(_paid_reveal_pending.fingerprint) != fingerprint: return _fail(&"paid_reveal_retry_required", "Retry the same Reveal", {})
		var retried := _commit_cost_free_candidate(_paid_reveal_pending.candidate)
		if retried.ok: _paid_reveal_pending.clear()
		return retried
	var candidate: Dictionary = state.candidate
	if state.phase == "PAID_UNSTARTED" and candidate.spec.capability_ids.has("forced_no_guess"):
		return _fail(&"debug_preparation_required", "", {})
	if str(request.difficulty_id) != str(candidate.spec.difficulty_id): return _fail(&"difficulty_mismatch", "", {})
	if _board_state.read_shell().flagged_indices.has(int(request.cell_index)): return _fail(&"cell_is_flagged", "", {})
	var layout: Dictionary
	if state.phase == "PREPARED_UNSTARTED":
		layout = candidate.layout
	else:
		var generated: Dictionary = _generation_port.call(&"materialize", candidate.spec, int(request.cell_index))
		if not generated.ok: return generated
		layout = generated.value.layout
	var reduced := _REDUCER.first_reveal(layout, int(request.cell_index), _board_state.read_shell())
	if not reduced.ok: return reduced
	var input := {"transaction_id": str(request.transaction_id), "identity": state.identity,
		"expected_revision": int(request.expected_revision), "request_fingerprint": str(prior.fingerprint),
		"cell_index": int(request.cell_index), "spec": candidate.spec}
	var prepared := _board_state.prepare_first_reveal(input, {"layout": layout, "board": reduced.value.board}, {} if state.has("round_paid") else candidate.paid_start_receipt)
	if not prepared.ok: return prepared
	prepared.value.candidate["result_override"] = {"ok": true, "code": &"paid_reveal_committed", "value": {"revision": int(state.revision) + 1}}
	_paid_reveal_pending = {"before": state, "fingerprint": fingerprint, "candidate": prepared.value.candidate}
	var committed := _commit_cost_free_candidate(prepared.value.candidate)
	if committed.ok: _paid_reveal_pending.clear()
	return committed


func _commit_cost_free_candidate(candidate: Dictionary, selected_difficulty: String = "") -> Dictionary:
	var committed := _board_state.commit(candidate)
	if committed.ok and not selected_difficulty.is_empty():
		_state_port.adopt_selected_difficulty(selected_difficulty)
	return committed


static func _round_is_paid(snapshot: Dictionary) -> bool:
	if snapshot.has("round_paid"): return snapshot.round_paid
	return snapshot.phase in ["PAID_UNSTARTED", "ACTIVE_VISIBLE", "ACTIVE_SUSPENDED", "SETTLING"] or (snapshot.get("candidate") is Dictionary and snapshot.candidate.has("paid_start_receipt"))


func _first_reveal(request: Dictionary) -> Dictionary:
	var profile := _consequence_profile_start("first_reveal_durable")
	var profile_tick := int(profile.get("_started_us", 0))
	var shape := _exact_keys(request, _FIRST_REVEAL_REQUEST_KEYS, &"invalid_request")
	if not shape.get("ok", false):
		return shape
	var transaction_id := str(request["transaction_id"])
	var fingerprint := _fingerprint(request)
	var captured: Dictionary = _board_state.read_state()
	var replay := _board_state.lookup_command_receipt(transaction_id, fingerprint)
	if replay.has("result"): return replay.result

	var verify := _verify_transaction(transaction_id, request["transaction_issuer_receipt"])
	profile_tick = _consequence_profile_phase(profile, "verify_transaction_us", profile_tick)
	if not verify.get("ok", false):
		return verify

	var phase: String = captured["phase"]
	if phase not in ["NONE", "UNPAID_UNSTARTED", "PREPARED_UNSTARTED"]:
		return _fail(&"first_reveal_requires_none_or_prepared_phase", "", {"phase": phase})
	if int(request["expected_revision"]) != int(captured["revision"]):
		return _fail(&"stale_revision", "", {})

	if phase in ["NONE", "UNPAID_UNSTARTED"] and _state_port.has_method("get_generation_capabilities"):
		var capabilities: Dictionary = _state_port.call(&"get_generation_capabilities")
		if not capabilities.get("ok", false): return capabilities
		if capabilities.value.capability_ids.has("forced_no_guess"):
			return _fail(&"debug_preparation_required", "", {})
	if _board_state.read_shell().flagged_indices.has(int(request["cell_index"])):
		return _fail(&"cell_is_flagged", "", {})
	var identity: Dictionary
	if phase in ["NONE", "UNPAID_UNSTARTED"]:
		var entry_context := get_entry_context(str(request["difficulty_id"]))
		if not entry_context.get("ok", false):
			return entry_context
		var context_value: Dictionary = entry_context["value"]
		if not bool(context_value["eligible"]) or context_value["identity"] == null:
			return _fail(&"not_eligible", "no eligible ordinal remains for a new round", {})
		identity = context_value["identity"]
	else:
		identity = captured["identity"]
	if request["expected_identity"] != identity:
		return _fail(&"identity_mismatch", "", {})

	var spec: Dictionary
	var layout: Dictionary
	if phase in ["NONE", "UNPAID_UNSTARTED"]:
		var spec_prepared: Dictionary = _state_port.call(&"prepare_spec", str(request["difficulty_id"]),
			transaction_id, request["transaction_issuer_receipt"])
		profile_tick = _consequence_profile_phase(profile, "prepare_spec_us", profile_tick)
		if not spec_prepared.get("ok", false):
			return spec_prepared
		spec = (spec_prepared["value"] as Dictionary)["spec"]
		var materialized: Dictionary = _generation_port.call(&"materialize", spec, int(request["cell_index"]))
		profile_tick = _consequence_profile_phase(profile, "materialize_us", profile_tick)
		if not materialized.get("ok", false):
			return materialized
		layout = (materialized["value"] as Dictionary)["layout"]
	else:
		var live_candidate: Dictionary = captured["candidate"]
		if int(request["cell_index"]) != int(live_candidate["forced_cell"]):
			return _fail(&"forced_cell_mismatch", "", {})
		if str(request["difficulty_id"]) != str((live_candidate["spec"] as Dictionary)["difficulty_id"]):
			return _fail(&"difficulty_mismatch", "", {})
		spec = live_candidate["spec"]
		layout = live_candidate["layout"]

	var reveal_result := _REDUCER.first_reveal(layout, int(request["cell_index"]), _board_state.read_shell())
	profile_tick = _consequence_profile_phase(profile, "reducer_us", profile_tick)
	if not reveal_result.get("ok", false):
		return reveal_result
	var board: Dictionary = (reveal_result["value"] as Dictionary)["board"]

	var capacity: Dictionary = _state_port.capture()
	if not capacity.ok: return capacity
	if not capacity.value.eligible:
		return _fail(&"insufficient_capacity", "no eligible ordinal or capacity remains", {})
	var board_input := {
		"transaction_id": transaction_id, "identity": identity,
		"expected_revision": int(request["expected_revision"]), "cell_index": int(request["cell_index"]),
		"spec": spec, "request_fingerprint": fingerprint,
	}
	var board_prepared := _board_state.prepare_first_reveal(board_input, {"layout": layout, "board": board}, {})
	profile_tick = _consequence_profile_phase(profile, "board_prepare_us", profile_tick)
	if not board_prepared.get("ok", false):
		return board_prepared
	var board_candidate: Dictionary = (board_prepared["value"] as Dictionary)["candidate"]

	board_candidate.result_override = {"ok": true, "code": &"first_reveal_committed",
		"value": {"revision": int(captured.revision) + 1}, "receipt": {}}
	var revealed := _board_state.commit(board_candidate)
	if revealed.ok: _state_port.consume_first_reveal_allowance()
	return _consequence_profile_result(profile, revealed)
