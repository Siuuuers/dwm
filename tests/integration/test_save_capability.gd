extends "res://addons/gut/test.gd"
# SaveManager save-capability and lock integration
# (docs/superpowers/plans/2026-07-17-phase-2r-03-lifecycle-save.md Task 6).

const SAVE_MANAGER_PATH := "res://autoload/SaveManager.gd"
const STORAGE_PATH := "res://scripts/infrastructure/storage/JsonFileStorage.gd"
const TEMP_PATH := "res://tests/support/TemporaryStorage.gd"
const TEMPORARY_STORAGE := preload("res://tests/support/TemporaryStorage.gd")

var _suite_counter := 0

func _artifacts_exist() -> bool:
	for path: String in [SAVE_MANAGER_PATH, STORAGE_PATH, TEMP_PATH]:
		if not ResourceLoader.exists(path, "Script"):
			return false
	return true

func _isolated_manager(suite_id: String) -> Node:
	_suite_counter += 1
	var created: Dictionary = TEMPORARY_STORAGE.create(
		"save-manager-capability-%s-%d" % [suite_id, _suite_counter])
	assert_true(created.get("ok", false), created.get("message", ""))
	if not created.get("ok", false):
		return null
	var root := str(created["value"]).path_join("saves")
	var storage: RefCounted = load(STORAGE_PATH).new(root)
	var manager: Node = load(SAVE_MANAGER_PATH).new()
	autofree(manager)
	assert_true(manager.initialize(storage)["ok"])
	return manager

var scene_fixture := preload("res://tests/support/SceneRunSaveFixture.gd").new()
var validation_scope := preload("res://tests/support/SceneValidationScope.gd").new()

func before_all() -> void:
	validation_scope.install(true)
	var setup := scene_fixture.setup(get_tree())
	assert_true(setup.ok, str(setup))

func after_all() -> void:
	scene_fixture.close()
	validation_scope.restore()

func test_capability_values_per_owner() -> void:
	assert_true(_artifacts_exist(), "artifacts must exist")
	if not _artifacts_exist():
		return
	var manager := _isolated_manager("capability_values")
	if manager == null:
		return
	assert_eq(manager.get_save_capability(), {"enabled": true, "silent": false, "deferred": false})
	assert_true(manager.acquire_save_lock(&"minesweeper_board")["ok"])
	assert_eq(manager.get_save_capability(), {"enabled": false, "silent": true, "deferred": false})
	assert_true(manager.release_save_lock(&"minesweeper_board")["ok"])
	assert_true(manager.acquire_save_lock(&"scene_transition")["ok"])
	assert_eq(manager.get_save_capability(), {"enabled": false, "silent": true, "deferred": true})
	assert_true(manager.release_save_lock(&"scene_transition")["ok"])
	assert_true(manager.acquire_save_lock(&"restore")["ok"])
	assert_eq(manager.get_save_capability(), {"enabled": false, "silent": true, "deferred": false})

func test_lock_idempotence_and_cross_owner_release() -> void:
	assert_true(_artifacts_exist(), "artifacts must exist")
	if not _artifacts_exist():
		return
	var manager := _isolated_manager("lock_rules")
	if manager == null:
		return
	assert_eq(manager.acquire_save_lock(&"bogus").get("code"), &"invalid_lock_owner")
	assert_true(manager.acquire_save_lock(&"restore")["ok"])
	var repeat: Dictionary = manager.acquire_save_lock(&"restore")
	assert_true(repeat["ok"] and repeat["value"]["already_locked"], "same owner is idempotent")
	assert_eq(manager.acquire_save_lock(&"minesweeper_board").get("code"), &"save_lock_held")
	assert_eq(manager.release_save_lock(&"minesweeper_board").get("code"), &"save_lock_mismatch",
		"another owner cannot release the lock")
	assert_true(manager.release_save_lock(&"restore")["ok"])
	assert_false(manager.is_save_locked())

func test_board_lock_is_silent_and_transition_defers() -> void:
	assert_true(_artifacts_exist(), "artifacts must exist")
	if not _artifacts_exist():
		return
	var manager := _isolated_manager("lock_behavior")
	if manager == null:
		return
	var seed: Dictionary = manager._journal.prepare_seed(scene_fixture.document, scene_fixture.document.current_snapshot)
	assert_true(seed.ok, str(seed))
	if not seed.ok: return
	assert_true(manager._journal.commit_prepared(seed.value.candidate).ok)
	var emissions: Array[Dictionary] = []
	manager.save_capability_changed.connect(func(c: Dictionary) -> void: emissions.append(c))

	assert_true(manager.acquire_save_lock(&"minesweeper_board")["ok"])
	var board_blocked: Dictionary = manager.quick_save_latest()
	assert_false(board_blocked["ok"])
	assert_eq(board_blocked["code"], &"save_locked")
	assert_eq(board_blocked["details"], {"silent": true, "deferred": false})
	assert_false(manager.save_exists(&"quick", -1), "the board lock queues nothing and writes nothing")
	assert_true(manager.release_save_lock(&"minesweeper_board")["ok"])

	assert_true(manager.acquire_save_lock(&"scene_transition")["ok"])
	var deferred: Dictionary = manager.autosave_latest()
	assert_false(deferred["ok"])
	assert_eq(deferred["details"], {"silent": true, "deferred": true})
	assert_false(manager.save_exists(&"autosave", -1), "the deferred save has not written yet")
	assert_true(manager.release_save_lock(&"scene_transition")["ok"])
	assert_true(manager.save_exists(&"autosave", -1),
		"releasing the transition lock fulfills the pending save")
	assert_true(emissions.size() >= 4, "each lock and release emits a capability change")

func test_deferred_save_fulfilled_at_next_checkpoint() -> void:
	assert_true(_artifacts_exist(), "artifacts must exist")
	if not _artifacts_exist():
		return
	var manager := _isolated_manager("deferred_checkpoint")
	if manager == null:
		return
	assert_true(manager._journal.reset("run-defer")["ok"])
	assert_true(manager.acquire_save_lock(&"scene_transition")["ok"])
	assert_false(manager.autosave_latest()["ok"], "no checkpoint yet, deferred")
	assert_true(manager.release_save_lock(&"scene_transition")["ok"])
	# Still no stable checkpoint, so the deferred autosave found nothing to write.
	assert_false(manager.save_exists(&"autosave", -1))
