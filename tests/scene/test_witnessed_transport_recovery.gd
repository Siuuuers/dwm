extends GutTest

const SCENE_PATH := "res://scenes/ui/witnessed/WitnessedTransportRecovery.tscn"
const LOCALIZATION := preload("res://autoload/LocalizationManager.gd")
const PROFILE := preload("res://autoload/ProfileManager.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")
var _localization: Node
var _added_cancel_joy_binding := false


class BackObserver extends Node:
	var count := 0
	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"ui_cancel", false): count += 1


func before_each() -> void:
	var profile: Node = autofree(PROFILE.new())
	assert_true(profile.initialize(STORAGE.new("witnessed-recovery-localization", FILES.new())).get("ok", false))
	_localization = autofree(LOCALIZATION.new())
	assert_true(_localization.initialize(profile).get("ok", false))
	var controller_back := InputEventJoypadButton.new()
	controller_back.button_index = JOY_BUTTON_B
	controller_back.device = 37
	_added_cancel_joy_binding = not InputMap.action_has_event(&"ui_cancel", controller_back)
	if _added_cancel_joy_binding: InputMap.action_add_event(&"ui_cancel", controller_back)


func after_each() -> void:
	if not _added_cancel_joy_binding: return
	var controller_back := InputEventJoypadButton.new()
	controller_back.button_index = JOY_BUTTON_B
	controller_back.device = 37
	InputMap.action_erase_event(&"ui_cancel", controller_back)
	_added_cancel_joy_binding = false


func _surface(locale: String = "en") -> Variant:
	var packed: PackedScene = load(SCENE_PATH)
	assert_not_null(packed, "the dedicated Witnessed recovery scene must exist")
	if packed == null:
		return null
	assert_true(_localization.set_locale(locale.replace("-", "_")).get("ok", false))
	var surface: Control = packed.instantiate()
	add_child_autofree(surface)
	assert_true(surface.bind_localization(_localization))
	return surface


func _key(surface: Control, code: Key, pressed: bool, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.shift_pressed = shift
	event.pressed = pressed
	surface.get_viewport().push_input(event, true)


func _tap_key(surface: Control, code: Key, shift: bool = false) -> void:
	_key(surface, code, true, shift)
	_key(surface, code, false, shift)


func _tap_controller_back(surface: Control) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_B
	event.device = 37
	event.pressed = true
	surface.get_viewport().push_input(event, true)
	event.pressed = false
	surface.get_viewport().push_input(event, true)


func test_uncertain_recovery_consumes_back_while_exposing_no_false_action() -> void:
	var surface: Variant = _surface()
	if surface == null: return
	var observer := BackObserver.new()
	surface.add_child(observer)
	assert_true(surface.configure_presentation("en", 100, "AfterHours", false, "standard"))
	assert_true(surface.present())
	await get_tree().process_frame
	_tap_key(surface, KEY_ESCAPE)
	_tap_controller_back(surface)
	await get_tree().process_frame
	assert_true(surface.is_presented(), "Back cannot escape an indeterminate recovery notice")
	assert_eq(observer.count, 0, "an inert recovery still owns both physical Back activations")


func test_hidden_and_dismissed_recovery_return_back_to_the_lower_owner() -> void:
	var surface: Variant = _surface()
	if surface == null: return
	var observer := BackObserver.new()
	surface.add_child(observer)
	assert_true(surface.configure_presentation("en", 100, "AfterHours", false, "standard"))
	assert_true(surface.present())
	await get_tree().process_frame
	surface.hide()
	_tap_key(surface, KEY_ESCAPE)
	_tap_controller_back(surface)
	await get_tree().process_frame
	assert_eq(observer.count, 2, "a hidden active component does not retain modal Back custody")
	surface.dismiss()
	surface.show()
	_tap_key(surface, KEY_ESCAPE)
	_tap_controller_back(surface)
	await get_tree().process_frame
	assert_eq(observer.count, 4, "an inactive component does not capture Back even if its node is visible")


func test_restart_notice_uses_the_operation_and_current_language() -> void:
	for locale: String in ["en", "zh-CN", "zh-HK", "ja", "ko"]:
		var surface: Variant = _surface(locale)
		assert_true(surface.configure_presentation(locale, 150, "Midnight", true, "deutan"))
		for entry: Array in [[&"preference", "witnessed.recovery.preference_uncertain"],
				[&"next", "witnessed.recovery.next_uncertain"], [&"settings", "settings.status.uncertain"]]:
			assert_true(surface.present(entry[0]))
			assert_eq(surface.message_label.text, _localization.t(entry[1]))
			assert_eq(surface.accessibility_name, surface.message_label.text)
			assert_eq(surface.message_label.language, locale)
		assert_true(surface.find_children("*", "BaseButton").is_empty())
		assert_eq(surface.mouse_filter, Control.MOUSE_FILTER_STOP)
		assert_false(surface.present(&"unknown"))
		assert_eq(surface.message_label.text, _localization.t("settings.status.uncertain"))
		surface.free()
