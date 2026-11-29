extends "res://tests/integration/authored_week_child.gd"

func test_caption_defers_recovery_styling_until_requested() -> void:
	_phase = "create"
	if not _setup_authored(false, "Day1"): return
	get_node("/root/SceneRouter").goto_menu()
	if not await _new_from_title(1, _expected[0].line_id): return
	assert_true(profile.set_preference(&"preferences.accessibility.high_contrast", true).get("ok", false))
	var caption: Node = _caption()
	var recovery: Control = caption.recovery_overlay
	assert_null(recovery.theme)
	assert_false(recovery.visible)
	caption._configure_recovery_presentation()
	assert_null(recovery.theme)
	caption._reading_recovery = {"stage": &"preference"}
	caption._configure_recovery_presentation()
	caption._reading_recovery.clear()
	assert_not_null(recovery.theme)
	assert_true(recovery.present())
	await get_tree().process_frame
	assert_true(recovery.visible)
	assert_true(recovery.find_children("*", "BaseButton").is_empty())
	assert_eq(recovery.message_label.text, get_node("/root/LocalizationManager").t("witnessed.recovery.preference_uncertain"))
	assert_eq(recovery.theme.get_color("paper_ink", "Settings"), preload("res://scripts/ui/SettingsTheme.gd").build("en", 125, &"after_hours", true).get_color("paper_ink", "Settings"))
	recovery.dismiss()
	caption._reading_recovery.clear()
