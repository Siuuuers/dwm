extends "res://tests/integration/authored_week_child.gd"
func test_authored_last_caption_save() -> void:
	_phase = "create"
	if not _setup_authored(): return
	get_node("/root/SceneRouter").goto_menu()
	if not await _new_from_title(1, _expected[0].line_id): return
	if not await _walk_authored(1, _expected.size() - 1): return
	var proof: Dictionary = await _save_authored(2, "last-caption")
	assert_false(proof.is_empty())
	assert_false("passage.umbrella" in profile.get_profile_snapshot().gallery_unlocks)
