extends "res://tests/integration/scene_manual_entry_child.gd"
## FINAL owners and physical saves. TEST content; creation/Save/Load use application
## ports, while admission, computer, board, departure, End and Retry use Viewport input.

func _optional_wait(line: String) -> bool:
	var deadline := Time.get_ticks_msec() + 20000
	while true:
		if bridge._runtime_adapter.current_line_id() == line and bridge._runtime_adapter.is_current_line_complete(): return true
		if Time.get_ticks_msec() >= deadline:
			await _screenshot("optional-timeout")
			fail_test("Optional path did not reach " + line + ": " + str(bridge.capture_reading_checkpoint(false)))
			return false
		await get_tree().process_frame
	return false

func _optional_closure(outcome: String) -> Dictionary:
	var found: Array = []
	var playable := 0
	for receipt: Dictionary in game.capture_run_snapshot_input().command_receipts.values():
		var result: Dictionary = receipt.get("scene_event", {}).get("result", {})
		if result.get("kind") == "challenge_playable": playable += 1
		if result.get("kind") == "challenge_closed": found.append(result)
	assert_eq(playable, 1)
	assert_eq(found.size(), 1)
	if found.size() != 1: return {}
	var closure: Dictionary = found[0]
	assert_eq(closure.outcome, outcome)
	assert_eq(closure.target_id, "target_a")
	if outcome == "never_started":
		assert_null(closure.attempt_proof)
	else:
		var proof: Dictionary = closure.attempt_proof
		var physical: Dictionary = game.capture_dating_challenge_state().value
		assert_eq(physical.state, "in_progress")
		assert_false(physical.board.terminal)
		assert_eq(proof.record_sha256, preload("res://scripts/domain/schedule/ScheduleStateSchema.gd").canonical_sha256(physical).value.sha256)
	assert_true(profile.get_profile_snapshot().dating_attempts.is_empty())
	return closure

func create_optional(mode: String) -> void:
	if not await _start_playable(): return
	var outcome := "unfinished" if mode == "unfinished" else "never_started"
	var host: Control = get_tree().current_scene
	var command := {}
	var board_before := {}
	var selected_sha := ""
	var future_record := {}
	if mode == "selected_absence":
		if not _ok(saves.save_latest_to_slot(3)): return
		selected_sha = FileAccess.get_sha256("user://saves/slot_3.json")
		assert_eq(selected_sha.length(), 64)
	if mode != "never_opened":
		await _click(_controls(host, "CheckComputer"))
		assert_true(host.is_computer_open())
		if not host.is_computer_open(): return
		var panel: Control = host.get_challenge_mount().get_node("SceneChallengePanel")
		command = panel._command.duplicate(true)
		assert_eq(panel.public_view.phase, "never_started")
		if mode in ["unfinished", "selected_absence"]:
			assert_true(panel.worksheet.grid.focus_cell(323))
			await get_tree().process_frame
			await _click(panel.worksheet.grid.cell_nodes[323])
			assert_eq(panel.public_view.phase, "active")
			if panel.public_view.phase != "active": return
			board_before = game.capture_dating_challenge_state().value.duplicate(true)
		await _click(_controls(host, "CheckComputer"))
		assert_false(host.is_computer_open())
	if mode == "selected_absence":
		future_record = board_before.duplicate(true)
		assert_false(future_record.is_empty())
		var prior_profile: Dictionary = profile.get_profile_snapshot()
		assert_true(prior_profile.dating_attempts.is_empty())
		var source_branch: String = game.capture_run_snapshot_input().lifecycle.branch_id
		var sheet: Node = get_node("/root/SceneRouter")._production_pause
		if not _ok(await sheet.open_scene_backup("load")): return
		var prepared: Dictionary = sheet._backup_port.prepare_action("load", "slot:3")
		if not _ok(prepared): return
		if not _ok(await sheet._backup_port.commit_action(prepared.value.token)): return
		var deadline := Time.get_ticks_msec() + 20000
		while ready_count < 2 and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		assert_eq(ready_count, 2)
		if ready_count != 2: return
		for frame: int in 4: await get_tree().process_frame
		# Ready restores ownership; the native caption can still be revealing.
		# Wait for real presentation completion before the one departure input.
		if not await _optional_wait("line.scene.test.b.one"): return
		await get_tree().process_frame
		if bridge.capture_reading_checkpoint(false).value.reading_session.boundary == "line":
			await _click(_caption().caption_text)
		assert_false(get_tree().paused)
		assert_false(get_tree().current_scene.is_computer_open())
		assert_eq(game.capture_run_snapshot_input().lifecycle.branch_id, source_branch)
		assert_eq(profile.get_profile_snapshot(), prior_profile, "Selected Load preserves the Profile.")
		assert_true(game.capture_dating_challenge_state().value.is_empty(), "Selected absence never imports the later source board.")
		assert_eq(FileAccess.get_sha256("user://saves/slot_3.json"), selected_sha)
		board_before = {}
	assert_false(bridge.is_computer_caption_held())
	var source: Dictionary = bridge.capture_reading_checkpoint(false)
	assert_eq(source.value.reading_session.boundary, "control", "Closing Computer alone does not advance dialogue.")
	var attempts_before: Dictionary = profile.get_profile_snapshot().dating_attempts
	await _click(_caption().caption_text)
	if not await _optional_wait("line.scene.test.b.two"): return
	assert_eq(profile.get_profile_snapshot().dating_attempts, attempts_before, "Departure does not create another attempt.")
	assert_eq(game.capture_dating_challenge_state().value, board_before)
	var before_end: Dictionary = game.capture_run_snapshot_input().duplicate(true)
	for receipt: Dictionary in before_end.command_receipts.values():
		assert_ne(receipt.get("scene_event", {}).get("result", {}).get("kind", ""), "challenge_closed")
	if not command.is_empty():
		assert_false(bootstrap._retained_dating_presentation_port.dispatch_scene_panel_action(command, "reveal", 0, 0).ok,
			"Departed board command cannot create another move.")
		assert_eq(game.capture_run_snapshot_input(), before_end)
	await _screenshot("optional-" + mode + "-before-end")
	await _click(_caption().caption_text)
	if not await _optional_wait("line.scene.test.a.one"): return
	var closure := _optional_closure(outcome)
	if closure.is_empty(): return
	assert_eq(ready_count, 2 if mode == "selected_absence" else 1)
	assert_eq(profile.get_profile_snapshot().dating_attempts, attempts_before, "End preserves physical history.")
	var save_button: Control = _controls(get_tree().current_scene, "Save")
	var deadline := Time.get_ticks_msec() + 10000
	while not save_button._admitted() and Time.get_ticks_msec() < deadline:
		await RenderingServer.frame_post_draw
	assert_true(save_button._admitted())
	if not save_button._admitted(): return
	await _click(save_button)
	var sheet: Node = get_node("/root/SceneRouter")._production_pause
	var save: Dictionary = sheet._backup_port.prepare_action("save", "slot:1")
	if not _ok(save): return
	if not _ok(await sheet._backup_port.commit_action(save.value.token)): return
	sheet.surface.leave_host()
	var saved: Dictionary = PARSER.parse_object(FileAccess.get_file_as_string("user://saves/slot_1.json"))
	if not _ok(saved): return
	var current: Dictionary = saved.value.current_snapshot.snapshot
	assert_false(current.has("command_receipts"))
	assert_eq(current.gameplay.scene_challenge_outcomes, game.scene_challenge_outcomes)
	var proof := {"mode": mode, "outcome": outcome, "creator_process_id": OS.get_process_id(),
		"outcomes": current.gameplay.scene_challenge_outcomes, "profile": profile.get_profile_snapshot(), "record": current.gameplay.route_context.get("active_dating_challenge", {}),
		"slot_sha256": FileAccess.get_sha256("user://saves/slot_1.json"),
		"selected_slot_sha256": selected_sha, "future_record": future_record, "creator_ready_count": ready_count}
	assert_eq(str(proof.slot_sha256).length(), 64)
	if mode == "selected_absence":
		assert_eq(FileAccess.get_sha256("user://saves/slot_3.json"), selected_sha)
	await _screenshot("optional-" + mode + "-target")
	if not _write_json("user://optional-proof.json", proof): return
	_write_json("res://.godot/ci/optional-" + mode + "-create-proof.json", proof)

func load_optional(mode: String) -> void:
	var parsed: Dictionary = PARSER.parse_object(FileAccess.get_file_as_string("user://optional-proof.json"))
	if not _ok(parsed): return
	var proof: Dictionary = parsed.value
	assert_ne(OS.get_process_id(), proof.creator_process_id)
	assert_eq(proof.mode, mode)
	assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"), proof.slot_sha256)
	if not _start_services(): return
	assert_eq(profile.get_profile_snapshot(), proof.profile)
	var backup: RefCounted = preload("res://scripts/application/backup/BackupPresentationPort.gd").new()
	if not _ok(backup.configure(saves, "title")): return
	var prepared: Dictionary = backup.prepare_action("load", "slot:1")
	if not _ok(prepared): return
	var loaded: Dictionary = backup.commit_action(prepared.value.token)
	assert_eq(loaded.get("code"), &"scene_activation_pending", str(loaded))
	if loaded.get("code") != &"scene_activation_pending" or not await _await_ready(): return
	if not await _optional_wait("line.scene.test.a.one"): return
	assert_eq(game.scene_challenge_outcomes, proof.outcomes)
	assert_eq(game.capture_dating_challenge_state().value, proof.record)
	assert_eq(profile.get_profile_snapshot(), proof.profile, "Load does not replay Challenge/history effects.")
	if not _ok(saves.save_latest_to_slot(2)): return
	assert_eq(game.scene_challenge_outcomes, proof.outcomes)
	assert_eq(profile.get_profile_snapshot(), proof.profile)
	assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"), proof.slot_sha256)
	if mode == "selected_absence":
		assert_eq(FileAccess.get_sha256("user://saves/slot_3.json"), proof.selected_slot_sha256)
		assert_false(proof.future_record.is_empty())
		assert_true(game.capture_dating_challenge_state().value.is_empty())
	proof["loader_process_id"] = OS.get_process_id()
	proof["ready_count"] = ready_count
	assert_eq(ready_count, 1)
	await _screenshot("optional-" + mode + "-restored")
	_write_json("res://.godot/ci/optional-" + mode + "-load-proof.json", proof)
