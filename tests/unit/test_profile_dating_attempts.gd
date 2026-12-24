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
		var altered: Dictionary = progress.record.duplicate(true)
		altered.envelope.extra = null
		assert_false(LEDGER.validate_record(altered), "Unexpected envelope field")
		altered.envelope.erase("prepared_layout")
		assert_false(LEDGER.validate_record(altered), "Substituted envelope field")
		altered.envelope.erase("extra")
		assert_false(LEDGER.validate_record(altered), "Missing envelope field")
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


func test_legacy_dispositions_preserve_the_seeded_sequence() -> void:
	var spec := {"explosion_stream_id": "minesweeper_explosion_v1", "explosion_nonce": "draw-0"}
	assert_eq(LEDGER.RULES.dispositions(spec, 0), [])
	assert_eq(LEDGER.RULES.dispositions(spec, 12), [
		"amused", "amused", "hatred", "hatred", "hatred", "upset",
		"amused", "upset", "upset", "upset", "amused", "upset",
	])


func test_scene_arrays_accept_integer_cells_and_check_every_mixed_value() -> void:
	var cells: Array[int] = [0, 13, 14, 323]
	var names: Array[StringName] = [&"move"]
	var ids: Array[String] = ["first", "second"]
	var flags: Array[bool] = [true, false]
	var invalid: Array[float] = [1.0]
	var actions: Array[Dictionary] = [{"revision": 1, "flags": flags, "ids": ids, "optional": null}]
	assert_true(LEDGER._scene_json(actions))
	actions[0].revision = 1.0
	assert_false(LEDGER._scene_json(actions))
	assert_false(LEDGER._scene_json({"indices": invalid}))
	assert_true(LEDGER._scene_json({"indices": cells}))
	assert_true(LEDGER._scene_json([0, 13, 14, 323, {"actions": [true, null, "flag"]}]))
	assert_false(LEDGER._scene_json([0, 13, 14, 323.0]))
	assert_false(LEDGER._scene_json([cells, {"actions": names}]))
	assert_false(LEDGER._scene_json([cells, {&"indices": cells}]))


func test_saved_first_reveal_survives_flags_and_reordering_but_not_missing_cells() -> void:
	var history: Dictionary = preload("res://scripts/validation/StrictJson.gd").parse_object(
		FileAccess.get_file_as_string("res://tests/fixtures/saves/archived_dating_attempts.json")).value
	var mines := []
	for row in 18:
		mines.append(row * 18 + 13)
		mines.append(row * 18 + 14)
	var layout := {"schema_version": 1, "width": 18, "height": 18, "mine_count": 36, "mine_indices": mines}
	for slot: Dictionary in history["TEST.scene.run"].values():
		var progress: Dictionary = slot.attempts[slot.first_attempt_id].progress_by_branch["TEST.scene.branch"]
		var record: Dictionary = progress.record
		var shell: Dictionary = record.envelope.shell
		record.board = LEDGER.REDUCER.first_reveal(layout, 0, shell).value.board
		record.envelope.special_cell = LEDGER.ENVELOPE.special_cell(record.spec, layout)
		var material := {"first_cell_index": 0, "layout": layout, "shell": shell}
		if record.schema_version == 4:
			record.phase = "active"
		else:
			record.mine_dispositions = LEDGER.RULES.dispositions(record.spec, 36)
			material.mine_dispositions = record.mine_dispositions
		progress.materialization_receipt = material
		assert_eq(record.board.revealed_indices.size(), 234)
		assert_true(LEDGER.validate(history).ok)
		for field: String in material.keys():
			var original: Variant = material[field]
			material[field] = 1 if field != "first_cell_index" else []
			assert_eq(LEDGER.validate(history).code, &"invalid_dating_materialization", field)
			material[field] = original
		var initial: Dictionary = history.duplicate(true)
		record.board = LEDGER.REDUCER.set_flag(record.board, 13, true, "test.flag").value.board.duplicate(true)
		progress.revision += 1
		assert_true(LEDGER.validate(history).ok)
		assert_true(LEDGER.preserves(initial, history))
		record.board.revealed_indices.reverse()
		assert_true(LEDGER.validate(history).ok)
		assert_true(LEDGER.preserves(initial, history))
		record.board.revealed_indices.pop_back()
		assert_eq(LEDGER.validate(history).code, &"invalid_dating_materialization")
		assert_false(LEDGER.preserves(initial, history))
		record.board.revealed_indices.append(0)
