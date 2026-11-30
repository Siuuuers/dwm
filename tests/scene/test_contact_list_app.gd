extends "res://addons/gut/test.gd"

func test_contact_scene_authors_no_identity_or_global_state_fallback() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/ui/ContactListApp.gd")
	for forbidden: String in [
		"/root", "GameState", "ApplicationBootstrap", "open:", "reply:", "day%d",
		"Time", "randi", "issue(", ".open_contact(", ".reply_invitation(",
	]:
		assert_false(source.contains(forbidden),
			"ContactListApp must not contain presentation-authored identity/global path: " + forbidden)
