extends GutTest
const PROFILE = preload("res://autoload/ProfileManager.gd")

func test_settings_disk_commits() -> void:
	var dir := OS.get_environment("DWM_TEST_ROOT").path_join("profile-probe")
	var storage := JsonFileStorage.new(dir)
	var owner := PROFILE.new()
	add_child_autofree(owner)
	var initialized: Dictionary = owner.initialize(storage)
	assert_true(initialized.ok)
	if not initialized.ok: return
	var mode := &"preferences.reading.auto_enabled"
	var initial: bool = owner.get_preference(mode)
	var times := []
	for i in 48:
		var expected := not initial if i % 2 == 0 else initial
		var revision: int = owner.get_profile_revision()
		var start := Time.get_ticks_usec()
		var changed: Dictionary = owner.set_preference(mode, expected)
		times.append(Time.get_ticks_usec()-start)
		assert_true(changed.ok)
		assert_eq(owner.get_preference(mode),expected)
		assert_eq(owner.get_profile_revision(),revision+1)
	var reopened := PROFILE.new()
	add_child_autofree(reopened)
	assert_true(reopened.initialize(JsonFileStorage.new(dir)).ok)
	assert_eq(reopened.get_profile_snapshot(),owner.get_profile_snapshot())
	print("PROFILE_DISK ",JSON.stringify({"times_us":times,"sha":FileAccess.get_sha256(dir.path_join("profile.json"))}))
