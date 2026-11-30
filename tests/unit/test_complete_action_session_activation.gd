extends GutTest

const GATE := preload("res://scripts/application/transaction/ApplicationMutationGate.gd")

class Bootstrap extends "res://autoload/ApplicationBootstrap.gd":
	var targets: Dictionary = {}
	var queued := 0
	func _target(key: StringName) -> Node: return targets.get(key)
	func _queue_live_continuation() -> void:
		queued += 1

class Save extends Node:
	signal live_session_ready()
	func initialize(_storage: Object) -> Dictionary: return {"ok": true}
	func configure_new_run_profile_owner(_profile: Object) -> Dictionary: return {"ok": true}

class Game extends Node:
	func capture_live_session() -> Dictionary:
		return {"ok": true, "value": {"active": true, "generation": 2, "run_id": "loaded-run"}}

func _fixture() -> Dictionary:
	var bootstrap: Node = autofree(Bootstrap.new())
	var save: Node = autofree(Save.new())
	bootstrap.targets = {&"SaveManager": save, &"ProfileManager": autofree(Node.new()),
		&"GameState": autofree(Game.new())}
	bootstrap._application_gate = GATE.new()
	return {"bootstrap": bootstrap, "save": save}

func test_loaded_session_queues_one_continuation_after_repeated_initialization() -> void:
	var f := _fixture()
	assert_true(f.bootstrap._run_stage(&"initialize_saves", &"final").ok)
	assert_true(f.bootstrap._run_stage(&"initialize_saves", &"final").ok)
	f.save.live_session_ready.emit()
	assert_eq(f.bootstrap.queued, 1)
	assert_eq(f.bootstrap._pending_live_continuation.run_id, "loaded-run")
