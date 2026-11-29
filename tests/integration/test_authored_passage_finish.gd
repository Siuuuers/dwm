extends "res://tests/integration/authored_week_child.gd"

func test_day7_passage_finishes_at_title_and_unlocks_gallery() -> void:
	_phase = "create"
	if not _setup_authored(): return
	var started: Dictionary = saves.start_scene_new_run("target.Day7.A", {"route_id": "scene",
		"content_version": 1, "audio_context": get_node("/root/AudioManager").get_semantic_audio_context()})
	assert_eq(started.get("code"), &"scene_activation_pending", str(started))
	if started.get("code") != &"scene_activation_pending" or not await _await_ready(): return
	var first: int = _entry_starts["Day7.A"]
	if not await _wait_line(_expected[first].line_id): return
	if not await _walk_authored(first + 1, _expected.size() - 1): return
	assert_false("passage.umbrella" in profile.get_profile_snapshot().gallery_unlocks)
	var finished := await _complete_authored()
	if finished.is_empty(): return
	var receipt_id := "passage:%s:gallery:passage.umbrella" % finished.run_id
	assert_eq(profile.get_profile_snapshot().gallery_transaction_receipts.get(receipt_id),
		{"ending_id": "passage.umbrella", "unlocked": true})
	var menu: Node = get_tree().current_scene
	await _click(menu._gallery_button)
	var deadline := Time.get_ticks_msec() + 15000
	while menu._gallery_instance == null and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	var gallery: Node = menu._gallery_instance
	assert_not_null(gallery)
	if gallery == null: return
	for tile: Button in gallery._ending_tile_grid.get_children():
		if tile.get_meta(&"gallery_record_id") == "passage.umbrella":
			await _click(tile)
			assert_eq(gallery._selected_id, "passage.umbrella")
			assert_false(gallery._replay_button.disabled)
			await _click(gallery._replay_button)
			assert_true(gallery._replay_owner.is_playing())
			if not gallery._replay_owner.is_playing(): return
			var first_line := "line.ending.alone.normal.001"
			assert_eq(bridge._reached_replay.card.receipt.line_id, first_line)
			assert_true(bridge._reached_replay.surface._current_body.is_visible_in_tree())
			assert_eq(bridge._reached_replay.surface._current_body.text, _texts[first_line])
			assert_eq(profile.get_profile_snapshot().gallery_transaction_receipts.get(receipt_id),
				{"ending_id": "passage.umbrella", "unlocked": true})
			assert_eq(game._run_lifecycle.to_dict(), finished)
			return
	fail_test("Gallery must show the passage completed on Day 7")
