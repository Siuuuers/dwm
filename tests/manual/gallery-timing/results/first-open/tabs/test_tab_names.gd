extends "res://tests/integration/test_gallery_empty_announcement.gd"

func _assert_names() -> void:
	var tabs: HBoxContainer = _gallery._gallery_tabs
	assert_eq(tabs.get_child_count(), 3)
	var keys := ["gallery.tab.records", "gallery.tab.artwork", "gallery.tab.dialogue"]
	for index in keys.size():
		var tab: Button = tabs.get_child(index)
		var expected: String = _localization.t(keys[index])
		assert_false(expected.is_empty())
		assert_eq(tab.text, expected)
		assert_eq(tab.accessibility_name, expected)
		assert_eq(str(tab.get_meta("copy_key")), keys[index])

func test_tab_names_at_mount_and_locale_changes(locale = use_parameters(["en","zh_CN","zh_HK","ja","ko"])) -> void:
	assert_true(_localization.set_locale(locale).ok)
	_gallery = GALLERY.instantiate()
	assert_true(_gallery.configure_title_host(_home, _localization, _profile).ok)
	_surface.add_child(_gallery)
	_assert_names()
	var secondary := "en" if str(locale) != "en" else "ja"
	assert_true(_localization.set_locale(secondary).ok)
	_assert_names()
	assert_true(_gallery.close_for_title_host())
	assert_true(_localization.set_locale(locale).ok)
	_gallery.open_in_title_host()
	_assert_names()
