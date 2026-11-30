extends "res://addons/gut/test.gd"

var fixture: RefCounted
var _scope := preload("res://tests/support/SceneValidationScope.gd").new()

func before_each() -> void:
	_scope.install(true)
	fixture = preload("res://tests/support/SceneNewRunFixture.gd").new()
	var setup: Dictionary = fixture.setup(get_tree())
	assert_true(setup.get("ok", false), str(setup))
	if not setup.get("ok", false): return
	var started: Dictionary = fixture.start()
	assert_eq(started.get("code"), &"scene_activation_pending", str(started))
	if started.get("code") == &"scene_activation_pending": fixture.confirm_activation()

func after_each() -> void:
	fixture.close()
	_scope.restore()

func _inputs() -> Dictionary:
	var snapshot: Dictionary = fixture.manager.get_latest_stable_checkpoint().value.bundle.snapshot
	var input: Dictionary = fixture.game.capture_run_snapshot_input().duplicate()
	# The diagnostic board participant does not install an empty live retry ledger.
	var live_board: Dictionary = input.desktop.board.merged({"command_receipts": {}}, true)
	input.desktop = input.desktop.merged({"board": live_board}, true)
	return {"snapshot_input": input, "dialogic_checkpoint": snapshot.narrative_checkpoint,
		"route_id": "scene", "active_app_id": null, "audio_context": {},
		"content_version": snapshot.content_version}

func test_session_exit_checkpoint_keeps_session_retirement_with_the_exit_owner() -> void:
	var handle: Dictionary = fixture.game.capture_live_session().value
	var lease: Dictionary = fixture.gate.acquire(&"session_abandonment")
	assert_true(lease.ok, str(lease))
	if not lease.ok: return
	var completed: Array = []
	fixture.manager.save_completed.connect(func(receipt: Dictionary) -> void: completed.append(receipt.duplicate(true)))
	var result: Dictionary = fixture.manager.save_session_exit_checkpoint(_inputs(), handle)
	assert_true(result.get("ok", false), str(result))
	if result.get("ok", false):
		assert_true(result.value.written)
		assert_eq(result.value.save_reason, "logout")
		assert_eq(completed.size(), 1)
		var saved: Dictionary = fixture.read_autosave()
		assert_true(saved.ok, str(saved))
		assert_eq(saved.value.current_snapshot.snapshot.run_id, handle.run_id)
	assert_eq(fixture.game.capture_live_session().value, handle,
		"the exit coordinator, not storage, owns retirement")
	assert_true(fixture.gate.is_lease_active(&"session_abandonment", lease.value.token))
	assert_true(fixture.gate.release(&"session_abandonment", lease.value.token).ok)
