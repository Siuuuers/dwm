extends "res://addons/gut/test.gd"
const MANIFEST := preload("res://scripts/data/AudioManifest.gd")
const OWNER := preload("res://scripts/narrative/DialogicEntryManifest.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")

func test_scene_music() -> void:
	var profile := get_node("/root/ProfileManager")
	var manager := get_node("/root/AudioManager")
	assert_true(profile.initialize(STORAGE.new("audio-scene",FILES.new())).ok)
	assert_true(manager.initialize(profile).ok)
	var selected := OWNER.scene_registration()
	assert_true(selected.ok)
	if not selected.ok: return
	var profile_before: Dictionary = profile.get_profile_snapshot().duplicate(true)
	var day := MANIFEST.make_scene_context(selected.value,"Day1","audio.bench.day1")
	var quiet := MANIFEST.make_scene_context(selected.value,"Day1.coda","audio.bench.coda")
	assert_true(day.ok and quiet.ok)
	var records := [day.value, quiet.value]
	for scene: Dictionary in records:
		var label := "music" if scene.selection != null else "silence"
		var start := Time.get_ticks_usec()
		var plan: Dictionary = manager.prepare_scene_admission(scene)
		var middle := Time.get_ticks_usec()
		var applied: Dictionary = manager.apply_scene_admission(plan.value)
		var stop := Time.get_ticks_usec()
		print("SCENE ",label," ",middle-start," ",stop-middle)
		assert_true(plan.ok and applied.ok)
		assert_eq(manager.get_semantic_audio_context(),scene)
		var player: AudioStreamPlayer = manager._playback_port._players[manager._music_player]
		var playback_id := 0
		if label == "music":
			assert_true(player.playing)
			assert_eq(player.stream.resource_path,"res://audio/bgm/story_theme.nsf")
			playback_id = player.get_stream_playback().get_instance_id()
		else:
			for id: StringName in manager.MUSIC_PLAYERS:
				assert_false(manager._playback_port._players[id].playing)
		for batch in 8:
			var ok := true
			start = Time.get_ticks_usec()
			for i in 64:
				var resolved := MANIFEST.resolve_scene_context(scene,selected.value)
				ok = ok and resolved.ok
			middle = Time.get_ticks_usec()
			for i in 64:
				var warm: Dictionary = manager.prepare_scene_admission(scene)
				var result: Dictionary = manager.apply_scene_admission(warm.value)
				ok = ok and warm.ok and result.get("unchanged",false)
			stop = Time.get_ticks_usec()
			print("BATCH ",label," ",middle-start," ",stop-middle)
			assert_true(ok)
			assert_eq(manager.get_semantic_audio_context(),scene)
			await get_tree().process_frame
		if label == "music":
			assert_eq(player.get_stream_playback().get_instance_id(),playback_id)
	for bad in ["A".repeat(64), "g".repeat(64), "0".repeat(63), StringName(day.value.registration_sha256), null, 42, "0".repeat(64)]:
		var malformed: Dictionary = day.value.duplicate(true)
		malformed.registration_sha256 = bad
		var resolved := MANIFEST.resolve_scene_context(malformed, selected.value)
		assert_false(resolved.ok)
		assert_eq(resolved.code, &"scene_audio_registration_mismatch" if typeof(bad)==TYPE_STRING and bad=="0".repeat(64) else &"invalid_scene_audio_context")
	assert_eq(profile.get_profile_snapshot(),profile_before)
	assert_true((await manager.shutdown()).ok)
