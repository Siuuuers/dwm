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


func test_archived_progress_rejects_wrong_slots_and_non_json_values() -> void:
	var history := preload("res://scripts/validation/StrictJson.gd").parse_object(
		FileAccess.get_file_as_string("res://tests/fixtures/saves/archived_dating_attempts.json"))
	assert_true(history.ok)
	var slots: Dictionary = history.value["TEST.scene.run"]
	assert_eq(slots.size(), 2)
	for slot_id: String in slots.keys():
		var slot: Dictionary = slots[slot_id]
		var progress: Dictionary = slot.attempts[slot.first_attempt_id].progress_by_branch["TEST.scene.branch"]
		assert_true(LEDGER.validate_record(progress.record))
		slots.erase(slot_id)
		slots["wrong_slot"] = slot
		assert_eq(LEDGER.validate(history.value).code, &"invalid_dating_attempt")
		slots.erase("wrong_slot")
		slots[slot_id] = slot
		for field: String in ["host", "schema_version", "phase", "board", "applied_result"]:
			var malformed: Dictionary = progress.record.duplicate()
			malformed[field] = {} if field == "board" else []
			assert_false(LEDGER.validate_record(malformed), field)
		if progress.record.schema_version == 4:
			progress.terminal_receipt = {"nested": [1.5]}
			assert_eq(LEDGER.validate(history.value).code, &"invalid_dating_attempt")
			progress.terminal_receipt = null
			var phase: String = progress.record.phase
			progress.record.phase = StringName(phase)
			assert_false(LEDGER.validate_record(progress.record))
			assert_eq(LEDGER.validate(history.value).code, &"invalid_dating_attempt")
			progress.record.phase = phase
	assert_true(LEDGER.validate(history.value).ok)
