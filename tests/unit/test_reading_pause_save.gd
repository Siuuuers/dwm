extends GutTest

## Manual checkpoint admission/composition: the native suspension/resume contract remains
## covered by test_narrative_pause_frontier. This fixture never writes a player record.
const CONTROLLER := preload("res://scripts/application/lifecycle/ProductionPauseController.gd")
const CAPTION := preload("res://scripts/ui/witnessed/WitnessedCaptionLayer.gd")
const SURFACE := preload("res://scenes/overlay/PauseSurface.tscn")
const BACKUP_PORT := preload("res://scripts/application/lifecycle/PauseBackupPresentationPort.gd")
class BackupCommitOwner extends RefCounted:
	var calls: Array[String] = []
	func commit_backup_action(token: String) -> Dictionary:
		calls.append("commit:" + token)
		return {"ok": true}
	func cancel_backup_action(token: String) -> void: calls.append("cancel:" + token)

class PausePreparation extends RefCounted:
	var owner: BackupCommitOwner
	var prepared := true
	func prepare_backup_save() -> Dictionary:
		owner.calls.append("prepare")
		return {"ok": prepared, "code": &"pause_source_changed"}
	func release_for_backup_load() -> Dictionary:
		owner.calls.append("release-load")
		return {"ok": true}
	func finish_backup_load(result: Dictionary) -> Dictionary:
		owner.calls.append("finish-load")
		return result

class Coordinator extends Node:
	var admitted := true
	func request_lifecycle_command(_command: StringName) -> Dictionary: return {"ok": admitted}
	func get_state() -> Dictionary: return {"ok": true, "value": {"state": &"Suspended"}}

class Bridge extends Node:
	var qualified := true
	var retained := true
	var captures: Array[bool] = []
	var checkpoint := {"timeline_id": "qualified.pre", "line_id": "qualified.first",
		"reading_session": {"version": 1, "session_id": "reading-session", "history": ["first"]}}
	func can_capture_reading_checkpoint() -> bool: return qualified
	func has_reading_session() -> bool: return retained
	func matches_reading_checkpoint(expected: Dictionary) -> bool: return qualified and checkpoint == expected
	func capture_reading_checkpoint(complete_reveal: bool = false) -> Dictionary:
		captures.append(complete_reveal)
		return {"ok": true, "value": checkpoint.duplicate(true)} if qualified else {"ok": false}

class BackupHost extends Control:
	var mode := &""
	var allow_entry := true
	var entry: Button
	func _ready() -> void:
		entry = Button.new()
		entry.text = "Slot 1"
		add_child(entry)
	func can_return_home() -> bool: return true
	func focus_entry(requested: StringName) -> bool:
		if not allow_entry: return false
		mode = requested
		entry.grab_focus()
		return true

class ChallengeOwner extends RefCounted:
	var record := {"physical_token": "reading-physical", "command_sha256": "reading-command",
		"completion_transaction_id": "reading-completion", "context": {"kind": "solo"}, "phase": "pre_challenge"}
	func capture_dating_challenge_state() -> Dictionary: return {"ok": true, "value": record.duplicate(true)}
	func matches_dating_challenge_state(expected: Dictionary) -> bool: return record == expected

class Router extends Node:
	var route := "scene"
	func get_current_route_id() -> String: return route
	func capture_scene_host_projection(_scene: Node) -> Dictionary: return {"ok": route == "scene"}

class SceneLifecycle extends RefCounted:
	var state := "PLAYING"
	func to_dict() -> Dictionary: return {"state": state, "run_id": "paused-run"}
	func is_scene_run() -> bool: return true

class SceneGame extends Node:
	var session := {"active": true, "run_id": "paused-run", "generation": 2}
	var _run_lifecycle := SceneLifecycle.new()
	func capture_live_session() -> Dictionary: return {"ok": true, "value": session.duplicate(true)}
	func capture_run_snapshot_input() -> Dictionary: return {"lifecycle": _run_lifecycle.to_dict()}

class BootstrapProbe extends "res://autoload/ApplicationBootstrap.gd":
	var targets: Dictionary = {}
	func _ready() -> void: pass
	func _target(key: StringName) -> Node: return targets.get(key)

var _controller: Node
var _coordinator: Coordinator
var _bridge: Bridge
var _caption: Node
var _native: DialogicNode_DialogText
var _challenge: ChallengeOwner
var _inputs: Dictionary
var _provider_calls := 0
var _provider_effect := Callable()
var _prior_scene: Node
var _prior_tree_paused := false

func before_each() -> void:
	_controller = CONTROLLER.new()
	_prior_scene = get_tree().current_scene
	_prior_tree_paused = get_tree().paused
	_provider_calls = 0
	_provider_effect = Callable()
	add_child(_controller)
	_coordinator = Coordinator.new()
	_controller.add_child(_coordinator)
	_controller.coordinator = _coordinator
	_controller._router = autofree(Router.new())
	_bridge = autofree(Bridge.new())
	_challenge = ChallengeOwner.new()
	_caption = CAPTION.new()
	_native = DialogicNode_DialogText.new()
	_caption.caption_text = _native
	_native.revealing = false
	_controller._caption = _caption
	_controller._handle = {"handle_id": "retained-reading-handle"}
	_controller._captured_source = {"route_id": "scene", "session": {"run_id": "retained-run"},
		"frontier": {"event_index": 7, "generation": 1, "request_id": "retained-request"}}
	_controller._services = {"bridge": _bridge, "backup_capture": _capture,
		"game_state": _challenge}
	_inputs = {"snapshot_input": {"lifecycle": {"run_id": "retained-run"},
		"gameplay": {"route_context": {"active_dating_challenge": _challenge.record.duplicate(true)}}},
		"route_id": "scene", "dialogic_checkpoint": _bridge.checkpoint.duplicate(true)}

func after_each() -> void:
	get_tree().paused = _prior_tree_paused
	get_tree().current_scene = _prior_scene if is_instance_valid(_prior_scene) else null
	_controller.free()
	_caption.free()
	_native.free()


func _capture() -> Dictionary:
	_provider_calls += 1
	if _provider_effect.is_valid(): _provider_effect.call()
	return {"ok": true, "value": _inputs.duplicate(true)}

func test_bootstrap_paused_checkpoint_provider_refuses_hospital_route() -> void:
	var bootstrap: Node = BootstrapProbe.new()
	add_child_autofree(bootstrap)
	var router: Node = autofree(Router.new())
	router.route = "hospital"
	var game: SceneGame = autofree(SceneGame.new())
	bootstrap.targets = {&"GameState": game, &"DialogicBridge": _bridge, &"SceneRouter": router,
		&"AudioManager": get_node("/root/AudioManager")}
	get_tree().paused = true
	var result: Dictionary = bootstrap._capture_paused_checkpoint_inputs()
	assert_eq(result.get("code"), &"backup_capture_unavailable")
	assert_eq(_bridge.captures, [])
	router.route = "scene"
	result = bootstrap._capture_paused_checkpoint_inputs()
	assert_true(result.ok)
	assert_eq(result.get("value", {}).get("dialogic_checkpoint"), _bridge.checkpoint)
	assert_eq(_bridge.captures, [false])

func test_qualified_full_line_save_captures_same_semantics_without_revealing_or_releasing() -> void:
	var held: Dictionary = _controller._handle.duplicate(true)
	var source: Dictionary = _controller._captured_source.duplicate(true)
	for query in 100: assert_true(_controller.can_save_backup())
	assert_eq(_bridge.captures, [], "capability never serializes the reading session")
	assert_eq(_provider_calls, 0)
	var result: Dictionary = _controller.capture_backup_checkpoint_inputs()
	assert_true(result.get("ok", false), str(result))
	if not result.get("ok", false): return
	assert_eq(result.value, _inputs)
	assert_eq(_bridge.captures, [false], "suspended capture never completes live reveal")
	assert_eq(_provider_calls, 1)
	assert_eq(_controller._handle, held)
	assert_eq(_controller._captured_source, source)
	result.value.dialogic_checkpoint.reading_session.history.append("copy-only")
	assert_eq(_inputs.dialogic_checkpoint.reading_session.history, ["first"])

func test_partial_pause_capability_and_capture_are_available_without_finishing_literal_reveal() -> void:
	_native.revealing = true
	_native.visible_characters = 7
	var generation := _native.get_reveal_generation()
	var source: Dictionary = _controller._captured_source.duplicate(true)
	var held: Dictionary = _controller._handle.duplicate(true)
	for query in 100: assert_true(_controller.can_save_backup())
	assert_eq(_bridge.captures, [], "capability never serializes or finishes the partial line")
	assert_eq(_provider_calls, 0)
	var captured: Dictionary = _controller.capture_backup_checkpoint_inputs()
	assert_true(captured.get("ok", false), str(captured))
	assert_eq(_bridge.captures, [false])
	assert_eq(_provider_calls, 1)
	assert_true(_native.revealing, "SaveManager also calls providers for background capability")
	assert_eq(_native.visible_characters, 7)
	assert_eq(_native.get_reveal_generation(), generation)
	assert_eq(_controller._captured_source, source)
	assert_eq(_controller._handle, held)

func test_unregistered_reading_stays_unavailable_without_capture() -> void:
	_bridge.qualified = false
	assert_false(_controller.can_save_backup())
	assert_eq(_controller.capture_backup_checkpoint_inputs().get("code"), &"pause_save_unavailable")
	assert_eq(_bridge.captures, [])
	assert_eq(_provider_calls, 0)

func test_refused_explicit_preparation_cannot_capture_or_finish_partial_reading() -> void:
	_native.revealing = true
	_coordinator.admitted = false
	assert_false(_controller.prepare_backup_save().get("ok", true))
	assert_true(_native.revealing)
	assert_eq(_bridge.captures, [])
	assert_eq(_provider_calls, 0)

func test_reading_capture_rejects_changed_route_run_checkpoint_or_semantic_source() -> void:
	var held: Dictionary = _controller._handle.duplicate(true)
	var initial: Dictionary = _inputs.duplicate(true)
	for field: String in ["route", "run", "checkpoint", "record", "live_record", "live", "admission"]:
		_inputs = initial.duplicate(true)
		_bridge.checkpoint = initial.dialogic_checkpoint.duplicate(true)
		_challenge.record = initial.snapshot_input.gameplay.route_context.active_dating_challenge.duplicate(true)
		_coordinator.admitted = true
		_provider_effect = Callable()
		if field == "route": _inputs.route_id = "main"
		elif field == "run": _inputs.snapshot_input.lifecycle.run_id = "foreign-run"
		elif field == "checkpoint": _inputs.dialogic_checkpoint.line_id = "foreign-line"
		elif field == "record": _inputs.snapshot_input.gameplay.route_context.active_dating_challenge.physical_token = "foreign-command"
		elif field == "live_record":
			_provider_effect = func() -> void: _challenge.record.physical_token = "foreign-command"
		elif field == "live":
			_provider_effect = func() -> void: _bridge.checkpoint.line_id = "foreign-line"
		else:
			_provider_effect = func() -> void: _coordinator.admitted = false
		var refused: Dictionary = _controller.capture_backup_checkpoint_inputs()
		assert_eq(refused.get("code"), &"pause_source_changed", field)
		assert_eq(_controller._handle, held, "failure preserves the exact suspension")
		assert_false(_native.revealing)

func test_history_custody_blocks_backup_and_quick_without_discarding_pause_handle() -> void:
	var held: Dictionary = _controller._handle.duplicate(true)
	_controller._history_caption = _caption
	assert_true(_controller.is_witnessed_history_open(_caption))
	assert_false(_controller._quick_input_admitted())
	assert_false(_controller.can_save_backup())
	assert_false(_controller.can_load_backup())
	assert_eq(_controller._backup_admission().get("code"), &"pause_backup_unavailable")
	assert_eq(_controller._handle, held)
	assert_eq(_provider_calls, 0)
	_controller._history_caption = null
	assert_true(_controller.can_save_backup())

func test_router_reading_facades_refuse_without_a_production_owner() -> void:
	var router: Node = preload("res://autoload/SceneRouter.gd").new()
	add_child_autofree(router)
	assert_false(router.can_open_witnessed_backup_save(_caption))
	assert_false((await router.open_witnessed_backup_save(_caption)).get("ok", true))
	assert_false(router.can_open_witnessed_history(_caption))
	assert_false((await router.open_witnessed_history(_caption)).get("ok", true))
	assert_false(router.is_witnessed_history_open(_caption))
	assert_false((await router.close_witnessed_history(_caption)).get("ok", true))

func test_direct_backup_save_uses_save_mode_and_failed_entry_keeps_continue_focus() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child_autofree(viewport)
	var surface: Control = SURFACE.instantiate()
	viewport.add_child(surface)
	var host := BackupHost.new()
	assert_true(surface.set_host(&"backup", host))
	surface.open_surface()
	host.allow_entry = false
	assert_false(surface.open_backup_save())
	assert_eq(surface.entered_action, &"")
	assert_true(surface.rows[&"continue"].has_focus())
	host.allow_entry = true
	assert_true(surface.open_backup_save())
	assert_eq(surface.entered_action, &"backup")
	assert_eq(host.mode, &"save")
	assert_true(host.entry.has_focus())
	assert_false(surface.open_backup_save(), "duplicate activation cannot reenter Backup")
	assert_false(surface.open_backup_load(), "another mode cannot displace the hosted Save")

func test_paused_save_commit_prepares_reveal_once_before_owner_commit_and_consumes_token() -> void:
	var owner := BackupCommitOwner.new()
	var pause := PausePreparation.new()
	pause.owner = owner
	var port := BACKUP_PORT.new()
	port._owner = owner
	port._pause = pause
	port._pending["quick-save"] = {"action": "save", "locator": "quick", "quick": true}
	var result: Dictionary = await port.commit_action("quick-save")
	assert_true(result.get("ok", false), str(result))
	assert_eq(owner.calls, ["prepare", "commit:quick-save"])
	assert_true(port._pending.is_empty())
	assert_false((await port.commit_action("quick-save")).get("ok", true))
	assert_eq(owner.calls, ["prepare", "commit:quick-save"], "stale activation cannot repeat reveal")

func test_refused_paused_save_preparation_cancels_exact_token_before_commit_and_load_stays_literal() -> void:
	var owner := BackupCommitOwner.new()
	var pause := PausePreparation.new()
	pause.owner = owner
	pause.prepared = false
	var port := BACKUP_PORT.new()
	port._owner = owner
	port._pause = pause
	port._pending["manual-save"] = {"action": "save", "locator": "slot:1"}
	var refused: Dictionary = await port.commit_action("manual-save")
	assert_eq(refused.get("code"), &"pause_source_changed")
	assert_eq(owner.calls, ["prepare", "cancel:manual-save"])
	assert_true(port._pending.is_empty())
	owner.calls.clear()
	port._pending["load"] = {"action": "load", "locator": "slot:1"}
	assert_true((await port.commit_action("load")).get("ok", false))
	assert_eq(owner.calls, ["release-load", "commit:load", "finish-load"], "Load never prepares reveal")
