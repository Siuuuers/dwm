extends "res://tests/integration/test_gallery_empty_announcement.gd"

func test_reopening_dialogue_reprojects_empty_status() -> void:
	await _mount_hidden()
	_gallery.open_in_title_host()
	await _settle()
	_gallery._show_gallery_tab("dialogue")
	assert_true(_gallery.close_for_title_host())
	_gallery.open_in_title_host()
	await _settle()
	print("HIDDEN_STATUS ", JSON.stringify([_status().text, _status().accessibility_name, _status().accessibility_live, _gallery._active_tab, _home.has_focus()]))
	assert_eq(_gallery._active_tab, "dialogue")
	assert_true(_home.has_focus())
	_assert_empty_live("en")
