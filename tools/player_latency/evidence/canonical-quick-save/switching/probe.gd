extends GutTest
## Isolated real locale/profile owners; callbacks never reach production persistence.
const HOST := preload("res://scenes/narrative/SceneHost.tscn")
const PROFILE := preload("res://autoload/ProfileManager.gd")
const LOCALIZATION := preload("res://autoload/LocalizationManager.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")
const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
const CONTROLS := "SceneControlsLayer/Surface/Controls/"

var _profile: Node
var _locale: Node
var _host: Control
var _surface: SubViewport
var _calls: Array[String] = []
var _allow := true

func before_each() -> void:
	_calls.clear()
	_allow = true
	_profile = PROFILE.new()
	_locale = LOCALIZATION.new()
	assert_true(_profile.initialize(STORAGE.new("scene-controls-localization", FILES.new())).get("ok", false))
	assert_true(_locale.initialize(_profile).get("ok", false))
	_surface = SubViewport.new()
	_surface.size = Vector2i(1280, 720)
	_surface.gui_embed_subwindows = true
	add_child(_surface)
	_mount_host()

func after_each() -> void:
	_surface.free()
	_locale.free()
	_profile.free()

func _mount_host() -> void:
	_host = HOST.instantiate()
	_host._localization = _locale
	_host._profile = _profile
	var actions := {}
	for action: String in ["computer_open", "computer_close", "apps", "contacts"]:
		actions[action] = _dispatch.bind(action)
	_host.configure_scene_controls(actions)
	_surface.add_child(_host)

func _dispatch(action: String) -> Dictionary:
	_calls.append(action)
	return {"ok": _allow}

func _button(node_name: String) -> Button:
	return _host.get_node(CONTROLS + node_name)

func test_live_locale_change_preserves_admitted_open_state_focus_and_dispatch() -> void:
	var computer := _button("CheckComputer")
	computer.pressed.emit()
	assert_eq(_calls, ["computer_open"])
	computer.grab_focus()
	for language: String in ["zh_HK", "zh_CN", "ja", "ko", "en"]:
		var start := Time.get_ticks_usec()
		var changed: Dictionary = _locale.set_locale(language)
		var committed := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var drawn := Time.get_ticks_usec()
		print("LOCALE_TIME ", language, " ", committed - start, " ", drawn - start)
		assert_true(changed.get("ok", false))
		assert_eq(computer.accessibility_name, _locale.t("scene.controls.close_computer"))
		assert_eq(computer.text, "", "centered chevron is drawn independently of font metrics")
		assert_true(computer.has_focus(), "presentation refresh retains focused button")
		assert_true(_host.is_computer_open())
		assert_true(_host.get_challenge_mount().visible)
	assert_eq(_calls, ["computer_open"], "projection dispatches no gameplay action")
	_allow = false
	computer.pressed.emit()
	assert_true(_host.is_computer_open())
	assert_eq(computer.accessibility_name, _locale.t("scene.controls.close_computer"))
	_allow = true
	computer.pressed.emit()
	assert_false(_host.is_computer_open())
	assert_eq(computer.accessibility_name, _locale.t("scene.controls.check_computer"))
	assert_eq(_calls, ["computer_open", "computer_close", "computer_close"])

