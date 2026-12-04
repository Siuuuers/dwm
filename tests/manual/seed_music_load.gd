extends "res://tests/integration/authored_week_child.gd"
func test_save_with_day_one_music() -> void:
	_phase = "create"
	if not _setup_authored(): return
	get_node("/root/SceneRouter").goto_menu()
	if not await _new_from_title(1,_expected[0].line_id): return
	if not await _walk_authored(1,10): return
	var audio := get_node("/root/AudioManager")
	var player: AudioStreamPlayer = audio._playback_port._players[audio._music_player]
	assert_true(player.playing)
	assert_eq(player.stream.resource_path,"res://audio/bgm/story_theme.nsf")
	var proof: Dictionary = await _save_authored(2,"music-day1")
	assert_false(proof.is_empty())
	assert_eq(proof.saved_native.line_id,_expected[10].line_id)
