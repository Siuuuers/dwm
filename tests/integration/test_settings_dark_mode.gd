extends GutTest

## Real Profile and Settings content. Only isolated prior ending completion receipts are fixtures.
const ARCHIVE := preload("res://tests/support/ArchivedGalleryProfile.gd")
const PROFILE := preload("res://autoload/ProfileManager.gd")
const LOCALIZATION := preload("res://autoload/LocalizationManager.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")
const CONTENT := preload("res://scenes/shared/SettingsContent.tscn")
const PATH := &"preferences.dark_mode.next_run_enabled"
var profile: Node
var files: RefCounted
var storage: RefCounted
var content: Control

func before_each() -> void:
	files = FILES.new()
	storage = STORAGE.new("settings-dark-mode.memory", files)
	profile = add_child_autofree(PROFILE.new())
	assert_true(profile.initialize(storage).ok)
	var localization: Node = add_child_autofree(LOCALIZATION.new())
	assert_true(localization.initialize(profile).ok)
	content = CONTENT.instantiate()
	content.host_context = "title"
	content.configure_services({"profile": profile, "localization": localization,
		"profile_reset_admission": func(): return true})
	add_child_autofree(content)
	content.select_category("records")

func _restore_unlocked_mode() -> void:
	var archived := ARCHIVE.document(profile)
	archived.preferences.dark_mode.available = true
	assert_true(profile.commit_prepared_profile(archived).ok)
	content._controller.refresh()

func test_dark_toggle_is_absent_until_archived_availability_and_failed_write_keeps_old_value() -> void:
	assert_true(content.rows.has(PATH))
	assert_false(content.rows[PATH].visible)
	assert_true(content.controls[PATH].disabled)
	# The public locked control is hidden and disabled; do not bypass it by
	# calling the generic preference controller with an impossible UI event.
	assert_false(profile.get_preference(PATH, false))
	_restore_unlocked_mode()
	assert_true(content.rows[PATH].visible)
	assert_false(content.controls[PATH].disabled)
	assert_ne(content.controls[PATH].accessibility_name, "settings.dark_mode_next_run_enabled")
	var before: Dictionary = profile.get_profile_snapshot()
	files.fail_after(files.operation_count() + 1)
	content.controls[PATH].button_pressed = true
	await get_tree().process_frame
	assert_eq(profile.get_profile_snapshot(), before)
	assert_false(content.controls[PATH].button_pressed, "failed persistence restores the actual checkbox")

func test_public_dark_toggle_persists_next_run_only_and_full_reset_hides_it_again() -> void:
	_restore_unlocked_mode()
	assert_true(content.rows[PATH].is_visible_in_tree())
	assert_false(content.controls[PATH].disabled)
	var game := get_node("/root/GameState")
	var current_run: Dictionary = game.capture_run_gameplay()
	content.controls[PATH].button_pressed = true
	await get_tree().process_frame
	assert_true(profile.get_preference(PATH, false))
	assert_true(content.controls[PATH].button_pressed)
	assert_eq(game.capture_run_gameplay(), current_run, "changing the next account preference does not recapture an active run")
	var reopened: Node = add_child_autofree(PROFILE.new())
	assert_true(reopened.initialize(storage).ok)
	assert_true(reopened.get_preference(PATH, false), "new Profile owner reads the durable preference")
	assert_true(profile.reset_entire_profile().ok)
	content._controller.refresh()
	assert_false(content.rows[PATH].visible)
	assert_false(profile.get_preference(PATH, false))

func test_clear_gallery_keeps_archived_dark_mode_available_on_reopen() -> void:
	_restore_unlocked_mode()
	assert_true(profile.reset_gallery().ok)
	var restored: Node = add_child_autofree(PROFILE.new())
	assert_true(restored.initialize(storage).ok)
	assert_true(restored.get_preference(&"preferences.dark_mode.available", false))
	assert_false(restored.get_preference(PATH, false))
