extends "res://addons/gut/test.gd"

const LEDGER := preload("res://scripts/profile/DatingAttemptLedger.gd")
const MANAGER := preload("res://autoload/ProfileManager.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const OPS := preload("res://tests/support/FakeFileOps.gd")

func test_saved_calendar_and_scene_attempts_survive_profile_edits_and_restart() -> void:
	var history := preload("res://scripts/validation/StrictJson.gd").parse_object(
		FileAccess.get_file_as_string("res://tests/fixtures/saves/archived_dating_attempts.json"))
	assert_true(history.ok)
	assert_true(LEDGER.validate(history.value).ok)
	var storage := STORAGE.new("profile-archived-dating", OPS.new())
	var manager := MANAGER.new()
	autofree(manager)
	assert_true(manager.initialize(storage).ok)
	var candidate: Dictionary = manager.get_profile_snapshot().duplicate()
	candidate.dating_attempts = history.value
	assert_true(manager.commit_prepared_profile(candidate).ok)
	assert_true(manager.set_preference(&"preferences.audio.music_volume", 0.4).ok)
	assert_true(manager.reset_gallery().ok)
	var restarted := MANAGER.new()
	autofree(restarted)
	assert_true(restarted.initialize(storage).ok)
	assert_eq(restarted.get_profile_snapshot().dating_attempts, history.value)
	var erased: Dictionary = restarted.get_profile_snapshot().duplicate()
	erased.dating_attempts = {}
	assert_false(restarted.commit_prepared_profile(erased).ok)
	assert_true(restarted.reset_entire_profile().ok)
	assert_eq(restarted.get_profile_snapshot().dating_attempts, {})

func test_physical_token_preserves_quoted_canonical_bytes() -> void:
	var legacy := preload("res://tests/support/retained/ScheduleStateSchema.gd")
	var command_hash := "command".sha256_text()
	for completion_id: String in ["scene.completion", "choice|2", "文\"章\\1\n"]:
		var expected := legacy.canonical_sha256(completion_id + "|" + command_hash)
		assert_true(expected.ok)
		assert_eq(LEDGER.physical_token(completion_id, command_hash), "dating_challenge." + expected.value.sha256)
