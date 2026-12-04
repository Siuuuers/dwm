class_name DatingPhysicalOwner
extends RefCounted

const READ_ONLY := preload("res://scripts/domain/ReadOnlyData.gd")
const CATALOG := preload("res://scripts/domain/minesweeper/MinesweeperBoardCatalog.gd")
const SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")
const REDUCER := preload("res://scripts/domain/minesweeper/MinesweeperBoardReducer.gd")
const CANONICAL := preload("res://scripts/domain/schedule/ScheduleStateSchema.gd")
const ENVELOPE := preload("res://scripts/application/run/DatingChallengeEnvelope.gd")
const CAPABILITIES := preload("res://scripts/domain/minesweeper/MinesweeperCapabilityRules.gd")
const RULES := preload("res://scripts/application/run/DatingChallengeRules.gd")
const ATTEMPTS := preload("res://scripts/profile/DatingAttemptLedger.gd")
const OWNER_KIND := "dating_challenge"
var _issuer: Object
var _game_state: Object
var _generation: Object
var _record: Dictionary = {}
var _validated_frozen_record: Dictionary = {}
var _admitted_command: Dictionary = {}
var _attempt_gate: Object
var _first_cell_index := -1
var _pending_checkpoint: Dictionary = {}
var _scene_bundle: Dictionary = {}
var _scene_authority: Object
var _scene_fatal := false
var _scene_checkpoint_in_flight := false
var _scene_lease := ""
var _scene_first_reveal_cell := -1

func configure(identity_issuer: Object, game_state: Object, gate: Object, generation: Object) -> Dictionary:
	if not is_instance_valid(identity_issuer) or not identity_issuer.has_method("issue") \
			or not is_instance_valid(game_state) or not game_state.has_method("capture_attempt_identity") \
			or not game_state.has_method("capture_dating_challenge_state") or not game_state.has_method("store_dating_challenge_state") \
			or not is_instance_valid(gate) or not gate.has_method("acquire") or not gate.has_method("release") \
			or not is_instance_valid(generation) or not generation.has_method("materialize"):
		return _fail(&"invalid_dating_owner_dependency")
	if _issuer != null:
		if [_issuer, _game_state, _attempt_gate, _generation] == [identity_issuer, game_state, gate, generation]:
			return _ok({"already_configured": true})
		return _fail(&"dating_owner_already_configured")
	_issuer = identity_issuer
	_game_state = game_state
	_attempt_gate = gate
	_generation = generation
	return _ok({"already_configured": false})

func owner_kind() -> String:
	return OWNER_KIND

func begin_physical(command: Dictionary) -> Dictionary:
	return _begin_scene(command)

func pull_physical(physical_token: String) -> Dictionary:
	return _pull_scene(physical_token)

func pull_scene_panel(physical_token: String) -> Dictionary:
	var view := _pull_scene(physical_token)
	if not view.ok: return view
	if not _record.is_empty():
		view.value.host = str(_record.spec.difficulty_id)
		return view
	var profile := _scene_board_profile()
	if not profile.ok: return profile
	view.value.host = str(profile.value.difficulty_id)
	if view.value.phase == "never_started":
		var preview := _scene_unstarted_board(profile.value)
		if not preview.ok: return preview
		view.value.actions = ["reveal"]
		view.value.board = preview.value
	return view

func dispatch_scene_panel_action(physical_token: String, action: String, cell_index: int,
		expected_revision: int) -> Dictionary:
	return _dispatch_scene(physical_token, action, cell_index, expected_revision, true)

func dispatch_physical(physical_token: String, action: String, cell_index: int,
		expected_revision: int) -> Dictionary:
	return _dispatch_scene(physical_token, action, cell_index, expected_revision)

func capture_reconciliation_state() -> Dictionary:
	var record := _record
	if not record.is_empty() and not record.is_read_only():
		# Reconciliation restores the published board, even during preparation of the next action.
		var published: Dictionary = _game_state.capture_dating_challenge_state()
		if not published.ok: return published
		record = published.value
	var backup := {"owner_id": get_instance_id(), "record": record,
		"admitted_command": _admitted_command, "pending_checkpoint": _pending_checkpoint,
		"first_reveal_cell": _scene_first_reveal_cell}
	READ_ONLY.freeze(backup)
	return _ok(backup)

func rollback_reconciliation_silent(backup: Dictionary) -> Dictionary:
	if backup.get("owner_id") != get_instance_id() or not backup.get("record") is Dictionary \
			or not backup.get("admitted_command") is Dictionary or not backup.get("pending_checkpoint") is Dictionary \
			or not backup.get("first_reveal_cell") is int:
		return _fail(&"invalid_dating_reconciliation_backup")
	for candidate: Dictionary in [backup.record, backup.pending_checkpoint]:
		if not candidate.is_empty() and not _valid_record(candidate, {}):
			return _fail(&"invalid_dating_reconciliation_backup")
	READ_ONLY.freeze(backup, true)
	_record = backup.record
	_admitted_command = backup.admitted_command
	_pending_checkpoint = backup.pending_checkpoint
	_scene_first_reveal_cell = backup.first_reveal_cell
	return _ok({})

func reconcile_restore_silent(_restored_snapshot: Dictionary) -> Dictionary:
	var captured: Dictionary = _game_state.capture_dating_challenge_state()
	if not captured.ok: return captured
	var stored: Dictionary = captured.value
	if not stored.is_empty() and not _valid_record(stored, {}):
		return _fail(&"invalid_restored_scene_challenge")
	_record = stored
	_pending_checkpoint = {}
	_admitted_command = {}
	_first_cell_index = -1
	_scene_first_reveal_cell = -1
	return _ok({})

func flush_pending_attempt() -> Dictionary:
	if not _record.is_empty() and not _scene_command():
		if _scene_fatal: return _fail(&"scene_challenge_fatal_custody")
		if _pending_checkpoint.is_empty() \
				and _attempt_gate != null and _attempt_gate.is_internal_owner_active(&"restore"):
			return _ok({"committed": false})
		if _pending_checkpoint.is_empty() \
				and is_instance_valid(_game_state) and _game_state.has_method("capture_scene_challenge_closure"):
			var closed: Dictionary = _game_state.capture_scene_challenge_closure(_record.context)
			if closed.get("ok", false) and _scene_closed_record_matches(closed.value):
				return _ok({"committed": false})
		if _pending_checkpoint.is_empty() \
				and is_instance_valid(_game_state) and _game_state.has_method("scene_challenge_is_suspended") \
				and _game_state.scene_challenge_is_suspended(_record):
			return _ok({"committed": false})
		return _fail(&"scene_challenge_readmission_required")
	return _flush_scene_pending()

func _store_scene_record() -> Dictionary:
	var reference := {"attempt_id": _record.spec.board_token,
		"branch_id": str(_game_state.capture_attempt_identity().branch_id), "generation": 1}
	reference.make_read_only()
	_game_state.route_context["dating_active_attempt_ref"] = reference
	return _game_state.store_dating_challenge_state(_record)

func _board_action(action: String, index: int, allowed_actions: Array) -> Dictionary:
	if action not in allowed_actions:
		return _fail(&"dating_challenge_action_unavailable")
	var reduced: Dictionary
	if _record.board == null:
		if action in ["flag", "unflag"]:
			var issued: Dictionary = _issue_board_transaction()
			if not issued.get("ok", false): return issued
			var marked: Dictionary = REDUCER.set_shell_flag(_record.envelope.shell, int(_record.spec.width),
				int(_record.spec.height), index, action == "flag", str(issued.value.token))
			if not marked.get("ok", false): return marked
			_record.envelope.shell = marked.value.shell
			return _ok({})
		var generated: Dictionary
		if _record.envelope.prepared_layout != null:
			if index != int(_record.envelope.forced_cell): return _fail(&"dating_forced_cell_mismatch")
			generated = _ok({"layout": _record.envelope.prepared_layout})
		else: generated = _generation.materialize(_record.spec, index)
		if not generated.get("ok", false): return generated
		if not generated.get("value") is Dictionary or not generated.value.get("layout") is Dictionary:
			return _fail(&"invalid_dating_layout")
		var layout: Dictionary = generated.value.layout
		if not SCHEMA.validate_layout(layout, _record.spec).get("ok", false):
			return _fail(&"invalid_dating_layout")
		_first_cell_index = index
		_record.envelope.special_cell = ENVELOPE.special_cell(_record.spec, layout)
		reduced = REDUCER.first_reveal(layout, index, _record.envelope.shell)
	else:
		var issued: Dictionary = _issue_board_transaction()
		if not issued.get("ok", false): return issued
		var transaction_id: String = str(issued.value.token)
		match action:
			"reveal": reduced = REDUCER.reveal(_record.board, index, transaction_id)
			"flag", "unflag": reduced = REDUCER.set_flag(_record.board, index, action == "flag", transaction_id)
			"chord": reduced = REDUCER.chord(_record.board, index, transaction_id)
			_: return _fail(&"dating_challenge_action_unavailable")
	if not reduced.get("ok", false): return reduced
	_record.board = reduced.value.board
	return _ok({})

func _issue_board_transaction() -> Dictionary:
	if _issuer.has_method("issue_deferred"):
		return _issuer.call(&"issue_deferred", &"transaction_id")
	return _issuer.call(&"issue", &"transaction_id")

func _make_spec(host: String, scene_dimensions: Dictionary = {}) -> Dictionary:
	var dimensions: Dictionary=CATALOG.lookup(host) if scene_dimensions.is_empty() else _ok(scene_dimensions)
	if not dimensions.get("ok",false): return dimensions
	var owned: Dictionary = CAPABILITIES.resolve_owned(_game_state.inventory)
	if not owned.get("ok", false): return owned
	var inputs: Dictionary = CAPABILITIES.build_spec_inputs(owned.value,
		int(_game_state.get_stat("pressure")), int(_game_state.penalty_points_today))
	if not inputs.get("ok", false): return inputs
	var values: Dictionary={}
	for pair: Array in [[&"board_id","board"],[&"placement_nonce","placement"],
			[&"debug_nonce","debug"],[&"explosion_nonce","explosion"]]:
		var defer_issue: bool = not scene_dimensions.is_empty() and pair[0] != &"explosion_nonce" and _issuer.has_method("issue_deferred")
		var issued: Dictionary = _issuer.issue_deferred(pair[0]) if defer_issue else _issuer.issue(pair[0])
		if not issued.get("ok",false): return issued
		values[pair[1]]={"token":str(issued.value.token),"receipt_id":str(issued.value.issuer_receipt.receipt_id)}
	var kind := "solo_challenge" if host=="canonical_solo" else "pair_challenge"
	var spec={"schema_version":1,"board_kind":kind,"board_token":values.board.token,
		"board_token_receipt_id":values.board.receipt_id,"difficulty_id":host,
		"width":dimensions.value.width,"height":dimensions.value.height,
		"base_mine_count":dimensions.value.base_mine_count,"pressure":inputs.value.pressure,"penalty_points_today":inputs.value.penalty_points_today,
		"raw_extra_mines":inputs.value.raw_extra_mines,"requested_mine_count":dimensions.value.base_mine_count + inputs.value.effective_extra_mines,
		"capability_ids":inputs.value.capability_ids,"placement_stream_id":"minesweeper_placement_v1",
		"placement_nonce":values.placement.token,"placement_nonce_receipt_id":values.placement.receipt_id,
		"debug_stream_id":"minesweeper_debug_v1","debug_nonce":values.debug.token,
		"debug_nonce_receipt_id":values.debug.receipt_id,"explosion_stream_id":"minesweeper_explosion_v1",
		"explosion_nonce":values.explosion.token,"explosion_nonce_receipt_id":values.explosion.receipt_id,
		"generator_version":"dwm_generator_v1","verifier_version":"visible_deduction_v1"}
	var valid := SCHEMA.check_spec(spec)
	return _ok(spec) if valid.ok else valid

func _shell_actions(index: int, flagged: bool, forced: int) -> Array:
	if _record.phase not in ["ready", "active"] or (forced >= 0 and index != forced): return []
	if flagged: return ["unflag"]
	return ["reveal"] if index == forced else ["reveal", "flag"]

func _project_shell() -> Dictionary:
	var shell: Dictionary = _record.envelope.shell
	var forced: int = int(_record.envelope.forced_cell)
	var cells: Array = []
	for index in int(_record.spec.width) * int(_record.spec.height):
		var flagged: bool = shell.flagged_indices.has(index)
		var actions := _shell_actions(index, flagged, forced)
		cells.append({"index": index, "face": "covered", "mark": "flag" if flagged else "none", "number": 0,
			"bracketed": index == forced, "inspectable": not actions.is_empty(), "pressable": not actions.is_empty(), "actions": actions})
	var estimate: Variant = null
	if _record.envelope.prepared_layout != null:
		estimate = int(_record.envelope.prepared_layout.mine_count)
	return {"width": _record.spec.width, "height": _record.spec.height, "revision": _revision(),
		"mine_estimate": estimate, "terminal": false, "custody": _record.phase not in ["ready", "active"], "cells": cells}

func _board_actions(terminal: bool, revealed: bool, flagged: bool, number: int) -> Array:
	if terminal: return []
	if revealed: return ["chord"] if number > 0 else []
	return ["unflag"] if flagged else ["reveal", "flag"]

func _cell_actions(index: int) -> Array:
	if index < 0 or index >= int(_record.spec.width) * int(_record.spec.height): return []
	if _record.board == null:
		return _shell_actions(index, _record.envelope.shell.flagged_indices.has(index), int(_record.envelope.forced_cell))
	var board: Dictionary = _record.board
	return _board_actions(board.terminal, board.revealed_indices.has(index), board.flagged_indices.has(index), int(board.adjacency_counts[index]))

func _project_validated_board(board: Dictionary) -> Dictionary:
	var cells: Array=[]
	var inspectable: bool = not bool(board.terminal)
	for index in int(board.width)*int(board.height):
		var revealed: bool=board.revealed_indices.has(index)
		var flagged: bool=board.flagged_indices.has(index)
		var cell={"index":index,"face":"revealed" if revealed else "covered","mark":"flag" if flagged else "none",
			"number":int(board.adjacency_counts[index]) if revealed else 0,"bracketed":false,
			"inspectable":inspectable,"pressable":false,"actions":[]}
		cell.actions = _board_actions(board.terminal, revealed, flagged, cell.number)
		if board.terminal and board.mine_indices.has(index):
			cell.face="covered" if flagged else "revealed"; cell.number=0; cell.mark="exploded" if index==board.exploded_index else ("correct_flag" if flagged else "mine")
		elif board.terminal and flagged:
			cell.mark = "correct_flag" if board.mine_indices.has(index) else "incorrect_flag"
		cell.pressable=not cell.actions.is_empty()
		cells.append(cell)
	return {"width":board.width,"height":board.height,"revision":board.revision,
		"mine_estimate":board.mine_count-board.flagged_indices.size(),"terminal":board.terminal,
		"custody":board.terminal,"cells":cells}

func _revision() -> int:
	return int(_record.board.revision) if _record.get("board") is Dictionary else _record.envelope.shell.actions.size()

func _valid_record(value: Dictionary, command: Dictionary) -> bool:
	if value.get("schema_version") != 4: return false
	if not is_same(value, _validated_frozen_record):
		if not ATTEMPTS.validate_record(value): return false
		if _containers_are_read_only(value): _validated_frozen_record = value
	return command.is_empty() or (value.context == command.get("context")
		and value.completion_transaction_id == command.get("completion_transaction_id")
		and value.command_sha256 == command.get("command_sha256"))

func _containers_are_read_only(value: Variant) -> bool:
	if value is Dictionary:
		if not value.is_read_only(): return false
		for key: String in value:
			if not _containers_are_read_only(value[key]): return false
	elif value is Array:
		if not value.is_read_only(): return false
		for child: Variant in value:
			if not _containers_are_read_only(child): return false
	return true

func _token(completion_id: String, command_hash: String) -> String:
	var hashed: Dictionary=CANONICAL.canonical_sha256(completion_id+"|"+command_hash)
	return "dating_challenge."+str(hashed.value.sha256) if hashed.get("ok",false) else ""

func _ok(value: Variant) -> Dictionary:
	return {"ok":true,"code":&"ok","value":value,"receipt":{}}
func _fail(code: StringName, value: Dictionary={}) -> Dictionary:
	var result={"ok":false,"code":code,"message":"","details":{}}
	if not value.is_empty(): result["value"] = value
	return result

func configure_scene_challenges(bundle: Dictionary, authority: Object) -> Dictionary:
	if _issuer == null or _attempt_gate == null or authority == null:
		return _fail(&"scene_challenge_dependencies_unavailable")
	for method: String in ["validate_scene_challenge_command", "validate_scene_challenge_end", "capture_scene_challenge_closure", "commit_scene_challenge_checkpoint", "commit_scene_challenge_closure"]:
		if not authority.has_method(method): return _fail(&"scene_challenge_authority_incomplete")
	if not preload("res://scripts/domain/narrative/SceneEventContract.gd").validate_bundle_structure(bundle).ok:
		return _fail(&"scene_challenge_registration_invalid")
	if _scene_authority != null:
		return _ok({}) if _scene_authority == authority and _scene_bundle == bundle else _fail(&"scene_challenge_already_configured")
	READ_ONLY.freeze(bundle, true)
	_scene_bundle = bundle
	_scene_authority = authority
	return _ok({})

func _scene_command() -> bool:
	return _admitted_command.get("context") is Dictionary and _admitted_command.context.get("kind") == "scene_challenge"

func _scene_authorize(command: Dictionary) -> Dictionary:
	if not command.get("context") is Dictionary or not command.get("completion_transaction_id") is String or not command.get("command_sha256") is String:
		return _fail(&"invalid_scene_challenge_command")
	if _scene_authority == null or ATTEMPTS.semantic_slot(command.get("context", {})).is_empty():
		return _fail(&"scene_challenge_unconfigured")
	return _scene_authority.validate_scene_challenge_command(command, _scene_bundle)

func admit_scene_continuation(command: Dictionary) -> Dictionary:
	var admitted := _scene_authorize(command)
	if not admitted.ok: return admitted
	if not _scene_command() or _admitted_command != command: return _begin_scene(command)
	return _ok({})

func prepare_scene_departure(command: Dictionary) -> Dictionary:
	var admitted := admit_scene_continuation(command)
	if not admitted.ok: return admitted
	return flush_pending_attempt()

func _scene_input_open() -> bool:
	if not is_instance_valid(_scene_authority): return false
	if not _scene_authority.has_method("capture_scene_challenge_command"): return true
	var current: Dictionary = _scene_authority.capture_scene_challenge_command()
	return current.get("ok", false) and current.value.command == _admitted_command

func _scene_story_binding() -> Dictionary:
	if _scene_authority.has_method("capture_scene_challenge_binding"):
		return _scene_authority.capture_scene_challenge_binding(_admitted_command)
	return _ok({"challenge_id": _admitted_command.context.challenge_id,
		"scene_occurrence": _admitted_command.context.scene_occurrence,
		"playable_command_id": _admitted_command.context.playable_command_id})

func _scene_closed() -> Dictionary:
	return _scene_authority.capture_scene_challenge_closure(_admitted_command.context)

func _scene_closed_record_matches(closed: Dictionary) -> bool:
	if closed.is_empty() or not is_instance_valid(_game_state) \
			or not _pending_checkpoint.is_empty(): return false
	if not _game_state.matches_dating_challenge_state(_record): return false
	var context: Dictionary = _record.get("context", _admitted_command.get("context", {}))
	var slot := ATTEMPTS.semantic_slot(context)
	if slot.is_empty() or closed.get("kind") != "challenge_closed": return false
	if closed.get("challenge_occurrence") != slot.trim_prefix("scene.challenge.") \
			or closed.get("playable_command_id") != context.get("playable_command_id"):
		if not _game_state.has_method("scene_physical_consumed") \
				or not _game_state.scene_physical_consumed(_record, _game_state.scene_challenge_outcomes): return false
	if _record.is_empty(): return closed.get("outcome") == "never_started"
	if not _valid_record(_record, {}): return false
	var expected := RULES.scene_closure_outcome(_record, {"perfect": true})
	return closed.get("kind") == "challenge_closed" and (closed.get("outcome") == expected \
		or (expected == "perfect" and closed.get("outcome") == "won"))

func _begin_scene(command: Dictionary) -> Dictionary:
	if _scene_fatal: return _fail(&"scene_challenge_fatal_custody")
	var admitted := _scene_authorize(command)
	if not admitted.get("ok", false): return admitted
	var closed: Dictionary = _scene_authority.capture_scene_challenge_closure(command.context)
	if not closed.get("ok", false): return closed
	if not closed.value.is_empty(): return _fail(&"scene_challenge_closed")
	if not _pending_checkpoint.is_empty():
		if not _valid_record(_pending_checkpoint, command): return _fail(&"scene_checkpoint_retry_required")
	else:
		_first_cell_index = -1
		var captured: Dictionary = _game_state.capture_dating_challenge_state()
		if not captured.ok: return captured
		var stored: Dictionary = captured.value
		if not stored.is_empty() and not _valid_record(stored, command):
			return _fail(&"scene_challenge_record_conflict")
		_record = stored
		_scene_first_reveal_cell = -1
	_admitted_command = admitted.value
	READ_ONLY.freeze(_admitted_command)
	return _ok({"physical_token": _token(command.completion_transaction_id, command.command_sha256), "command_sha256": command.command_sha256,
		"command": _admitted_command})

func _pull_scene(token: String) -> Dictionary:
	return _include_public_board(_read_scene(token))

func _include_public_board(view: Dictionary) -> Dictionary:
	if view.ok and view.value.phase not in ["closed", "never_started"]:
		view.value.board = _project_shell() if _record.board == null else _project_validated_board(_record.board)
	return view

func _read_scene(token: String) -> Dictionary:
	if not _scene_command(): return _fail(&"scene_challenge_unadmitted")
	if _scene_fatal: return _fail(&"scene_challenge_fatal_custody")
	if token != _token(_admitted_command.completion_transaction_id, _admitted_command.command_sha256): return _fail(&"scene_challenge_unavailable")
	var closed := _scene_closed()
	if not closed.ok: return closed
	if not closed.value.is_empty():
		if not _scene_closed_record_matches(closed.value): return _fail(&"scene_challenge_record_conflict")
		return _ok({"phase": "closed", "state": closed.value.outcome, "actions": [], "board": null})
	var admitted := _scene_authorize(_admitted_command)
	if not admitted.ok: return admitted
	if not _pending_checkpoint.is_empty(): _record = _pending_checkpoint
	if _record.is_empty(): return _ok({"phase": "never_started", "state": "never_started", "actions": ["start"], "board": null, "revision": 0})
	if not _valid_record(_record, _admitted_command): return _fail(&"scene_challenge_record_invalid")
	var actions: Array = []
	if not _pending_checkpoint.is_empty(): actions = ["retry"]
	elif _record.phase == "preparing": actions = ["prepare"]
	elif _record.phase in ["ready", "active"]: actions = ["reveal", "flag", "unflag", "chord"]
	var detail := {}
	if _record.phase == "terminal":
		detail = {"outcome": str(_record.board.outcome), "perfect_reasons": RULES.perfect_reasons(_record.board)}
	return _ok({"phase": "checkpoint_retry" if not _pending_checkpoint.is_empty() else _record.phase,
		"state": _record.state, "actions": actions, "board": null, "revision": _revision(), "result": detail})


func _scene_board_profile() -> Dictionary:
	var challenge := {}
	for row: Dictionary in _scene_bundle.challenges:
		if row.challenge_id == _admitted_command.context.challenge_id: challenge = row
	var selected := {}
	for row: Dictionary in _scene_bundle.board_profiles:
		if row.board_profile_id == challenge.get("board_profile_id"): selected = row
	if selected.is_empty() or selected.difficulty_id not in ["canonical_solo", "canonical_pair"] \
			or selected.capability_policy_id != "owned_inventory_v1":
		return _fail(&"scene_board_profile_unsupported")
	return _ok(selected)

func _scene_unstarted_board(selected: Dictionary) -> Dictionary:
	var owned: Dictionary = CAPABILITIES.resolve_owned(_game_state.inventory)
	if not owned.get("ok", false): return owned
	var inputs: Dictionary = CAPABILITIES.build_spec_inputs(owned.value,
		int(_game_state.get_stat("pressure")), int(_game_state.penalty_points_today))
	if not inputs.get("ok", false): return inputs
	var cells: Array = []
	for index in int(selected.width) * int(selected.height):
		cells.append({"index": index, "face": "covered", "mark": "none", "number": 0,
			"bracketed": false, "inspectable": true, "pressable": true, "actions": ["reveal"]})
	return _ok({"width": int(selected.width), "height": int(selected.height), "revision": 0,
		"mine_estimate": int(selected.base_mine_count) + int(inputs.value.effective_extra_mines),
		"terminal": false, "custody": false, "cells": cells})

func _dispatch_scene(token: String, action: String, index: int, revision: int, from_panel: bool = false) -> Dictionary:
	if not _scene_input_open(): return _fail(&"scene_challenge_command_refused")
	var view := _read_scene(token)
	if not view.ok: return view
	if from_panel and action == "reveal" and revision == 0 and _pending_checkpoint.is_empty():
		if _record.get("phase") == "preparing" and index == int(_record.envelope.forced_cell):
			view.value.host = str(_record.spec.difficulty_id)
			return _include_public_board(view)
		if index == _scene_first_reveal_cell and _record.get("board") is Dictionary:
			return _include_public_board(view)
	if from_panel and view.value.phase == "never_started":
		var profile := _scene_board_profile()
		if not profile.ok: return profile
		if action != "reveal" or revision != 0 or index < 0 or index >= int(profile.value.width) * int(profile.value.height):
			return _fail(&"scene_challenge_command_refused")
		action = "first_reveal"
	elif action not in view.value.actions or revision != int(view.value.get("revision", 0)):
		return _fail(&"scene_challenge_command_refused")
	var allowed_actions := _cell_actions(index) if action in ["reveal", "flag", "unflag", "chord"] else []
	var lease: Dictionary = _attempt_gate.acquire(&"causal_transaction")
	if not lease.ok: return lease
	_scene_lease = str(lease.value.token)
	var result := _scene_action(action, index, allowed_actions)
	_scene_lease = ""
	var released: Dictionary = _attempt_gate.release(&"causal_transaction", str(lease.value.token))
	return result if released.ok else released

func _scene_action(action: String, index: int, allowed_actions: Array) -> Dictionary:
	if action == "retry": return _scene_checkpoint()
	var prior := _record
	if not prior.is_empty():
		# Reducers replace the board, shell and preparation; only the enclosing maps are edited.
		_record = prior.duplicate()
		if prior.board == null: _record.envelope = prior.envelope.duplicate()
	_first_cell_index = -1
	var changed: Dictionary
	if action == "start": changed = _scene_start()
	elif action == "first_reveal":
		changed = _scene_start(index)
		if changed.get("ok", false) and _record.phase == "ready":
			changed = _board_action("reveal", index, _cell_actions(index))
	elif action == "prepare": changed = _scene_prepare()
	else:
		changed = _board_action(action, index, allowed_actions)
	if changed.ok and _record.board != null:
		_record.phase = "terminal" if _record.board.terminal else "active"
		_record.state = ("lost" if str(_record.board.outcome) == "exploded" else "won") if _record.board.terminal else "in_progress"
	if not changed.ok or not _valid_record(_record, _admitted_command):
		_record = prior
		_first_cell_index = -1
		return changed if not changed.ok else _fail(&"scene_challenge_record_invalid")
	if _first_cell_index >= 0: _scene_first_reveal_cell = _first_cell_index
	_first_cell_index = -1
	if _pending_checkpoint.is_empty():
		READ_ONLY.freeze(_record)
		if _containers_are_read_only(_record): _validated_frozen_record = _record
		_pending_checkpoint = _record
	return _scene_checkpoint()

func _scene_start(first_reveal_index: int = -1) -> Dictionary:
	if not _record.is_empty(): return _fail(&"scene_challenge_already_started")
	var selected_result: Dictionary = _scene_board_profile()
	if not selected_result.get("ok", false): return selected_result
	var selected: Dictionary = selected_result.value
	var spec: Dictionary = _make_spec(str(selected.difficulty_id), {"width": selected.width, "height": selected.height, "base_mine_count": selected.base_mine_count})
	if not spec.ok: return spec
	for key: String in ["board_kind", "difficulty_id", "width", "height", "base_mine_count", "generator_version", "verifier_version"]:
		if spec.value[key] != selected[key]: return _fail(&"scene_board_profile_unsupported")
	_record = {"schema_version": 4, "completion_transaction_id": _admitted_command.completion_transaction_id,
		"command_sha256": _admitted_command.command_sha256, "physical_token": _token(_admitted_command.completion_transaction_id, _admitted_command.command_sha256),
		"context": _admitted_command.context, "host": "scene_challenge", "spec": spec.value,
		"board": null, "envelope": ENVELOPE.make(), "phase": "ready", "state": "in_progress", "applied_result": {}}

	if _record.spec.capability_ids.has("forced_no_guess"):
		var begun: Dictionary = _generation.begin_search_at_cell(_record.spec, first_reveal_index) \
			if first_reveal_index >= 0 and _generation.has_method("begin_search_at_cell") else _generation.begin_search(_record.spec)
		if not begun.ok: return begun
		_record.envelope.preparation = CanonicalJsonWriter.normalize_engine_values(begun.value.frontier)
		_record.envelope.forced_cell = first_reveal_index
		_record.phase = "preparing"
	return _ok({})

func _scene_prepare() -> Dictionary:
	var accepted_reveal: int = int(_record.envelope.forced_cell)
	var advanced: Dictionary = preload("res://scripts/domain/minesweeper/MinesweeperBoardGenerator.gd").run_debug_slice(_record.envelope.preparation)
	if not advanced.ok: return advanced
	var frontier: Dictionary = CanonicalJsonWriter.normalize_engine_values(advanced.value.preparation)
	if frontier.status == "searching":
		_record.envelope.preparation = frontier
		_record.phase = "preparing"
	elif frontier.status == "certified":
		var layout := {"schema_version": 1, "width": int(_record.spec.width), "height": int(_record.spec.height),
			"mine_indices": frontier.candidate_state.mine_indices, "mine_count": int(frontier.candidate_state.mine_count)}
		_record.envelope.prepared_layout = layout
		_record.envelope.forced_cell = int(frontier.forced_cell)
		_record.envelope.special_cell = ENVELOPE.special_cell(_record.spec, layout)
		_record.envelope.preparation = null
		_record.phase = "ready"
		if accepted_reveal >= 0:
			var revealed: Dictionary = _board_action("reveal", accepted_reveal, _cell_actions(accepted_reveal))
			if not revealed.ok: return revealed
	else: return _fail(&"scene_preparation_result_invalid")
	return _ok({})

func _scene_checkpoint() -> Dictionary:
	if _pending_checkpoint.is_empty():
		READ_ONLY.freeze(_record)
		_pending_checkpoint = _record
	else:
		_record = _pending_checkpoint
	var applied := _store_scene_record()
	if not applied.ok: return applied
	_scene_checkpoint_in_flight = true
	var saved: Dictionary = _scene_authority.commit_scene_challenge_checkpoint(_record, _game_state.route_context.dating_active_attempt_ref, _scene_lease)
	_scene_checkpoint_in_flight = false
	if not saved.get("ok", false):
		_retain_scene_failure_custody(saved)
		return saved
	if not _scene_publication_reference(saved.get("value", {}).get("publication")):
		_scene_fatal = true
		return _fail(&"scene_checkpoint_unconfirmed")
	_pending_checkpoint = {}
	return _pull_scene(_record.physical_token)

func _scene_publication_reference(reference: Variant) -> bool:
	if not reference is Dictionary: return false
	var keys: Array = reference.keys(); keys.sort()
	return keys == ["kind", "state_sha256"] and reference.kind == "live" \
		and reference.state_sha256 is String and reference.state_sha256.length() == 64 \
		and reference.state_sha256.is_valid_hex_number(false) and reference.state_sha256 == reference.state_sha256.to_lower()

func close_scene_challenge(token: String) -> Dictionary:
	var view := _pull_scene(token)
	if not view.ok: return view
	if view.value.phase == "closed": return _fail(&"scene_challenge_closed")
	var lease: Dictionary = _attempt_gate.acquire(&"causal_transaction")
	if not lease.ok: return lease
	_scene_lease = str(lease.value.token)
	var result := _close_scene_locked()
	_scene_lease = ""
	var released: Dictionary = _attempt_gate.release(&"causal_transaction", str(lease.value.token))
	return result if released.ok else released

func close_scene_challenge_owned(lease: String) -> Dictionary:
	if _scene_authority != _game_state or not _attempt_gate.is_lease_active(&"causal_transaction", lease) \
			or not _scene_lease.is_empty(): return _fail(&"scene_challenge_lease_required")
	var admitted := _scene_authorize(_admitted_command)
	if not admitted.ok: return admitted
	_scene_lease = lease
	var result := _close_scene_locked()
	_scene_lease = ""
	return result

func _close_scene_locked() -> Dictionary:
	var end: Dictionary = _scene_authority.validate_scene_challenge_end(_admitted_command)
	if not end.get("ok", false): return end
	if not _pending_checkpoint.is_empty():
		var retried := _scene_checkpoint()
		if not retried.ok: return retried
	var proof: Variant = null
	var outcome := "never_started"
	if not _record.is_empty():
		var applied := _store_scene_record()
		if not applied.ok: return applied
		_scene_checkpoint_in_flight = true
		var reference: Dictionary = _game_state.route_context.dating_active_attempt_ref
		var source: Dictionary = _scene_authority.commit_scene_challenge_checkpoint(_record, reference, _scene_lease)
		_scene_checkpoint_in_flight = false
		if not source.get("ok", false):
			_retain_scene_failure_custody(source)
			return source
		if not _scene_publication_reference(source.get("value", {}).get("publication")):
			_scene_fatal = true
			return _fail(&"scene_checkpoint_unconfirmed")
		_pending_checkpoint = {}
		var hashed: Dictionary = CANONICAL.canonical_sha256(_record)
		if not hashed.ok: return hashed
		proof = {"run_id": str(_game_state.capture_attempt_identity().run_id), "slot_id": ATTEMPTS.semantic_slot(_record.context), "attempt_id": _record.spec.board_token,
			"branch_id": reference.branch_id, "generation": reference.generation, "revision": _revision() + 1,
			"record_sha256": hashed.value.sha256, "publication": source.value.publication}
		outcome = "unfinished" if _record.state == "in_progress" else str(_record.state)
	var binding := _scene_story_binding()
	if not binding.ok: return binding
	var challenge := {}
	for row: Dictionary in _scene_bundle.challenges:
		if row.challenge_id == binding.value.challenge_id: challenge = row
	outcome = RULES.scene_closure_outcome(_record, challenge.get("targets", {}))
	if not challenge.get("targets", {}).has(outcome): return _fail(&"scene_challenge_target_missing")
	var result := {"kind": "challenge_closed", "challenge_occurrence": ATTEMPTS.semantic_slot({"kind": "scene_challenge",
			"scene_occurrence": binding.value.scene_occurrence, "challenge_id": binding.value.challenge_id,
			"playable_command_id": binding.value.playable_command_id,
			"registration_sha256": _admitted_command.context.registration_sha256}).trim_prefix("scene.challenge."),
		"playable_command_id": binding.value.playable_command_id, "attempt_proof": proof,
		"outcome": outcome, "target_id": challenge.targets[outcome]}
	var closed: Dictionary = _scene_authority.commit_scene_challenge_closure(_admitted_command, result)
	if not closed.get("ok", false):
		_retain_scene_failure_custody(closed)
		return closed
	if not closed.get("value") is Dictionary or closed.value != result:
		_scene_fatal = true
		return _fail(&"scene_closure_ack_invalid")
	var retained: Dictionary = _scene_closed()
	if not retained.get("ok", false) or retained.get("value") != result:
		_scene_fatal = true
		return _fail(&"scene_closure_ack_invalid")
	return closed

func _flush_scene_pending() -> Dictionary:
	if _scene_checkpoint_in_flight: return _ok({"committed": false})
	if _scene_fatal: return _fail(&"scene_challenge_fatal_custody")
	if _record.is_empty() or (_pending_checkpoint.is_empty()): return _ok({"committed": false})
	var closed := _scene_closed()
	if not closed.ok: return closed
	if not closed.value.is_empty():
		return _ok({"committed": false}) if _scene_closed_record_matches(closed.value) else _fail(&"scene_challenge_record_conflict")
	var admitted := _scene_authorize(_admitted_command)
	if not admitted.ok: return admitted
	var lease := {}
	var prior_lease := _scene_lease
	if not _attempt_gate.is_internal_owner_active(&"causal_transaction"):
		lease = _attempt_gate.acquire(&"causal_transaction")
		if not lease.ok: return lease
		_scene_lease = str(lease.value.token)
	var result := _scene_checkpoint()
	_scene_lease = prior_lease
	if not lease.is_empty():
		var released: Dictionary = _attempt_gate.release(&"causal_transaction", str(lease.value.token))
		if not released.ok: return released
	return _ok({"committed": true}) if result.ok else result

func _retain_scene_failure_custody(result: Dictionary) -> void:
	var unwritten: bool = typeof(result.get("committed")) == TYPE_BOOL and result.committed == false
	var rolled_back: bool = typeof(result.get("rolled_back")) == TYPE_BOOL and result.rolled_back == true
	_scene_fatal = not (unwritten or rolled_back) or result.get("committed") == true \
		or result.get("fatal") == true or str(result.get("code", "")) == "APPLICATION_FATAL"
