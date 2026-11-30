extends "res://addons/gut/test.gd"

const FIXTURE := preload("res://tests/support/SceneNewRunFixture.gd")
const PARTICIPANT := preload("res://scripts/application/restore/RunRestoreParticipant.gd")

func test_scene_plan_backup_and_live_inventory_have_independent_lifetimes() -> void:
	var scope := preload("res://tests/support/SceneValidationScope.gd").new()
	scope.install(true)
	var fixture := FIXTURE.new()
	var setup: Dictionary = fixture.setup(get_tree())
	assert_true(setup.ok, str(setup))
	if setup.ok:
		var board := preload("res://scripts/domain/minesweeper/DesktopBoardState.gd").new()
		fixture.participants = fixture.participants.merged({"desktop_board": preload("res://scripts/application/restore/DesktopBoardRestoreParticipant.gd").new(board, fixture.issuer)}, true)
		assert_true(fixture.manager.configure_scene_restore_participants(fixture.participants).ok)
		var started: Dictionary = fixture.start()
		assert_eq(started.get("code"), &"scene_activation_pending", str(started))
		if started.get("code") == &"scene_activation_pending":
			fixture.confirm_activation()
			assert_true(fixture.game.configure_desktop_snapshot_provider(func() -> Dictionary:
				return {"board": board.read_state(), "consequence": fixture.game._desktop_snapshot.consequence}).ok)
			_check_installation(fixture)
	fixture.close()
	scope.restore()

func _check_installation(fixture: RefCounted) -> void:
	var owner: Node = fixture.game
	var participant := PARTICIPANT.new(owner)
	var snapshot: Dictionary = fixture.manager.get_latest_stable_checkpoint().value.bundle.snapshot
	assert_true(snapshot.gameplay.inventory.is_read_only())
	var plan: Dictionary = participant._prepare_admitted_snapshot(snapshot).value.run_plan
	assert_same(plan.snapshot, snapshot)
	watch_signals(owner)
	var applied := participant.apply_silent(plan)
	assert_true(applied.ok, str(applied))
	if not applied.ok: return
	var captured := participant.capture()
	assert_true(captured.ok, str(captured))
	if not captured.ok: return
	var backup: Dictionary = captured.value.backup
	assert_same(backup.contacts, snapshot.contacts)
	assert_true(backup.contacts.is_read_only())
	assert_same(backup.desktop.consequence, snapshot.desktop.consequence)
	assert_true(backup.desktop.consequence.is_read_only())
	var recorded_inventory: Dictionary = backup.gameplay.inventory
	owner.inventory["TEST.after.capture"] = 1
	assert_false(snapshot.gameplay.inventory.has("TEST.after.capture"))
	assert_false(recorded_inventory.has("TEST.after.capture"))
	var restored := participant.rollback_silent(captured.value)
	assert_true(restored.ok, str(restored))
	if not restored.ok: return
	assert_eq(owner.inventory, recorded_inventory)
	owner.inventory["TEST.after.rollback"] = 1
	assert_false(recorded_inventory.has("TEST.after.rollback"))
	assert_false(snapshot.gameplay.inventory.has("TEST.after.rollback"))
	assert_signal_not_emitted(owner, "save_relevant_state_changed")
	assert_true(participant.finalize().ok)
	assert_signal_emit_count(owner, "save_relevant_state_changed", 1)
