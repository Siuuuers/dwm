extends "res://addons/gut/test.gd"

func test_contact_scene_authors_no_identity_or_global_state_fallback() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/ui/ContactListApp.gd")
	for forbidden: String in [
		"/root", "GameState", "ApplicationBootstrap", "open:", "reply:", "day%d",
		"Time", "randi", "issue(", ".open_contact(", ".reply_invitation(",
	]:
		assert_false(source.contains(forbidden),
			"ContactListApp must not contain presentation-authored identity/global path: " + forbidden)

func test_hidden_unconfigured_window_styles_on_first_show() -> void:
	var app: Control = load("res://scenes/apps/ContactListApp.tscn").instantiate()
	app.hide()
	add_child_autofree(app)
	assert_null(app.contacts_panel.theme)
	app.show()
	assert_not_null(app.contacts_panel.theme)
	assert_eq(app.contacts_panel.font_size, 24)
	assert_eq(app.contacts_panel.rows[0].accessibility_name, "Priscilla")
	assert_eq(app._hide_button.accessibility_name, "Back to desktop")
	var installed: Theme = app.contacts_panel.theme
	app.hide()
	app.show()
	assert_same(app.contacts_panel.theme, installed)
