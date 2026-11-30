class_name GameStateConditionHospitalPort
extends RefCounted

const VIEW := preload("res://tests/support/retained/ScheduleViewState.gd")
const CONSEQUENCE := preload("res://scripts/domain/desktop/DesktopConsequenceState.gd")
const BOARD := preload("res://scripts/domain/minesweeper/DesktopBoardState.gd")

var _game: Object
var _issuer: Object
var _day_advance: Object
var _view: Object
var _board: Object
var _consequence: Object
var _capture_inputs := Callable()
var _published_days: Dictionary = {}
func configure(game_state: Object, identity_issuer: Object, causal_day_advance: Object,
		schedule_view: Object, board_state: Object, consequence_state: Object,
		checkpoint_inputs: Callable) -> Dictionary:
	if game_state == null or not game_state.has_method("capture_run_gameplay"):
		return _fail(&"invalid_game_state")
	if identity_issuer == null or not identity_issuer.has_method("derive_child") \
			or causal_day_advance == null or not causal_day_advance.has_method("commit_advance") \
			or schedule_view == null or not schedule_view.has_method("install_restored_view") \
			or board_state == null or not board_state.has_method("prepare_restore") \
			or consequence_state == null or not consequence_state.has_method("prepare_restore") \
			or not checkpoint_inputs.is_valid(): return _fail(&"invalid_condition_hospital_owners")
	if _game != null:
		return _ok({}) if _game == game_state and _issuer == identity_issuer \
			and _day_advance == causal_day_advance and _view == schedule_view and _board == board_state \
			and _consequence == consequence_state and _capture_inputs == checkpoint_inputs \
			else _fail(&"condition_hospital_adapter_already_configured")
	_game = game_state
	_issuer = identity_issuer
	_day_advance = causal_day_advance
	_view = schedule_view
	_board = board_state
	_consequence = consequence_state
	_capture_inputs = checkpoint_inputs
	return _ok({})

func compose_checkpoint_inputs(lifecycle: Dictionary, owner_candidate: Variant,
		consequence_candidate: Variant = null) -> Dictionary:
	var inputs: Dictionary = _capture_inputs.call(lifecycle.duplicate(true))
	for key: String in ["snapshot_input", "dialogic_checkpoint", "route_id", "active_app_id", "audio_context", "content_version"]:
		if not inputs.has(key): return _fail(&"condition_hospital_checkpoint_inputs_incomplete")
	var snapshot: Dictionary = inputs.snapshot_input.duplicate(true)
	snapshot["lifecycle"] = lifecycle.duplicate(true)
	snapshot["schedule_view"] = _view.snapshot().value.view
	snapshot["desktop"] = {"board": _board.read_state(), "consequence": _consequence.capture().value.state}
	if owner_candidate is Dictionary:
		for key: String in owner_candidate:
			if key == "desktop":
				for part: String in owner_candidate.desktop: snapshot.desktop[part] = owner_candidate.desktop[part].duplicate(true)
			else: snapshot[key] = owner_candidate[key].duplicate(true)
	if consequence_candidate is Dictionary: snapshot.desktop.consequence = consequence_candidate.state_after.duplicate(true)
	inputs["snapshot_input"] = snapshot
	inputs["dialogic_checkpoint"] = {}
	inputs["route_id"] = "main"
	return _ok({"checkpoint_inputs": inputs})

func _prepare_day(plan: Dictionary) -> Dictionary:
	var resolution := {"receipt_id": str(plan.resolution_receipt.receipt_id),
		"provenance": plan.resolution_receipt.receipt_provenance.duplicate(true)}
	var request := {"resolution_kind": "condition_hospital", "source_resolution_receipt": resolution,
		"run_id": plan.run_id, "branch_id": plan.branch_id,
		"desktop_timeline_generation": plan.desktop_timeline_generation, "source_day": plan.source_day,
		"source_causal_day_instance": plan.causal_day_instance,
		"source_causal_day_instance_issuer_receipt": plan.causal_day_instance_issuer_receipt}
	var prepared: Dictionary = _day_advance.prepare_advance(request)
	if not prepared.get("ok", false): return prepared
	var committed: Dictionary = _day_advance.commit_advance(prepared.value.day_advance_identity_candidate)
	if not committed.get("ok", false): return committed
	var allocation: Dictionary = committed.value.day_advance_identity_receipt
	var saved: Dictionary = _game.capture_run_gameplay()
	var gameplay := saved.merged({
		"stats": saved.stats.merged({"health": 6, "pressure": 3, "motivation": 7}, true),
		"minesweeper_rounds_left": 2, "minesweeper_app_rounds_finished_today": 0,
		"minesweeper_money_earned_today": 0, "penalty_points_today": 0,
		"condition_effects_today": [], "condition_streak_days": 0, "condition_resolved_day": 0,
		"daily_opened_contacts": {}, "daily_group_invitation_generated": false,
		"daily_group_invitation_pair": [], "pending_date_entries": [],
		"pending_date_entry_index": 0, "pending_date_friend_id": "", "pending_hospital": false,
	}, true)
	var target_day := int(allocation.target_day)
	var causal := str(allocation.target_causal_day_instance)
	var view: Dictionary = VIEW.make_empty(target_day, causal).value.view
	view.condition_departure_receipts = _view.snapshot().value.view.condition_departure_receipts
	var consequence: Dictionary = CONSEQUENCE.make_empty({"causal_day_instance": causal,
		"causal_day_instance_issuer_receipt": allocation.target_causal_day_instance_issuer_receipt}).value.state
	var owner := {"gameplay": gameplay,
		"committed_schedule": {"schema_version": 1, "day": target_day, "registry_fingerprint": null,
			"entries": [], "commit_receipt": null}, "schedule_view": view,
		"desktop": {"board": BOARD.empty_snapshot(), "consequence": consequence}}
	return _ok({"target_day": target_day, "target_causal_day_instance": causal,
		"target_causal_day_instance_issuer_receipt": allocation.target_causal_day_instance_issuer_receipt,
		"owner_candidate": owner, "output": {"target_day": target_day,
			"target_causal_day_instance": causal,
			"target_causal_day_instance_issuer_receipt": allocation.target_causal_day_instance_issuer_receipt,
			"day_advance_identity_receipt": allocation}})

static func _ok(value: Dictionary) -> Dictionary:
	return {"ok": true, "code": &"ok", "value": value, "receipt": {}}

static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "message": str(code), "details": {}}

func publish_stage(stage_id: String, candidate: Variant) -> Dictionary:
	if stage_id != "advance_day" or not candidate is Dictionary: return _ok({})
	var causal := str(candidate.schedule_view.causal_day_instance)
	if _published_days.has(causal): return _ok({})
	_published_days[causal] = true
	_game.emit_signal("day_changed", int(candidate.schedule_view.day))
	_game.emit_signal("daily_state_reset")
	_game.emit_signal("save_relevant_state_changed")
	return _ok({})
