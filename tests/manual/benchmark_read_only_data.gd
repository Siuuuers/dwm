extends GutTest

const READ_ONLY := preload("res://scripts/domain/ReadOnlyData.gd")
const MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")

func test_freeze_scene_registration() -> void:
	var source := FileAccess.get_file_as_string(MANIFEST.SCENE_STORY_BUNDLE_PATH)
	var registration: Dictionary = str_to_var(source)
	var expected := var_to_bytes(registration)
	assert_false(registration.is_empty())
	print("registration_sha256=", source.sha256_text())
	for sample in 28:
		var copy := registration.duplicate(true)
		var start := Time.get_ticks_usec()
		READ_ONLY.freeze(copy, true)
		var elapsed := Time.get_ticks_usec() - start
		assert_true(copy.is_read_only())
		assert_true(copy.scene_programme.entries[0].is_read_only())
		assert_eq(var_to_bytes(copy), expected)
		print("sample=%d freeze_us=%d" % [sample, elapsed])
