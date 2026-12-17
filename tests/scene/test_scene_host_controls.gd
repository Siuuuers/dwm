extends GutTest
## Host routing contract; production save/restart is covered by the cloud journey.
const SCENE := preload("res://scenes/narrative/SceneHost.tscn")

class CountingHost extends "res://scripts/ui/SceneHost.gd":
	var presentation_refreshes := 0
	func _refresh_presentation(locale: String = "") -> void:
		presentation_refreshes += 1
		super._refresh_presentation(locale)

class Actions extends RefCounted:
	var calls: Array[String] = []
	var allow := true
	func dispatch(action: String) -> Dictionary:
		calls.append(action)
		return {"ok": allow}

var _host: Control
var _actions: Actions

func before_each() -> void:
	_actions = Actions.new()
	_host = SCENE.instantiate()
	_host.set_script(CountingHost)
	var actions := {}
	for action: String in ["computer_open", "computer_close", "apps", "contacts"]:
		actions[action] = _actions.dispatch.bind(action)
	_host.configure_scene_controls(actions)
	add_child_autofree(_host)

func test_open_close_only_changes_view_after_admitted_callback() -> void:
	assert_false(_host.is_computer_open())
	assert_false(_host.get_challenge_mount().visible)
	_host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer").pressed.emit()
	assert_eq(_actions.calls, ["computer_open"])
	assert_true(_host.is_computer_open())
	assert_true(_host.get_challenge_mount().visible)
	assert_false(get_tree().paused, "Computer UI never pauses the scene tree or board.")
	_actions.allow = false
	_host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer").pressed.emit()
	assert_true(_host.is_computer_open(), "Refused close retains the admitted view.")
	_actions.allow = true
	_host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer").pressed.emit()
	assert_false(_host.is_computer_open())
	assert_eq(_actions.calls, ["computer_open", "computer_close", "computer_close"])

func test_refused_open_does_not_display_an_unadmitted_panel() -> void:
	_actions.allow = false
	_host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer").pressed.emit()
	assert_false(_host.is_computer_open())
	assert_false(_host.get_challenge_mount().visible)

func test_settings_close_restores_invoker_after_hiding_desktop_focus() -> void:
	var prior_scene := get_tree().current_scene
	_host.reparent(get_tree().root)
	get_tree().current_scene = _host
	var settings := Button.new()
	_host.add_child(settings)
	var launcher := Button.new()
	_host.get_computer_mount().add_child(launcher)
	_host.configure_scene_controls({
		"computer_open": _actions.dispatch.bind("computer_open"),
		"settings": func() -> Dictionary:
			_host.set_computer_content_visible(true)
			_host.set_computer_open(true)
			launcher.grab_focus()
			return {"ok": true},
		"computer_close": func() -> Dictionary:
			launcher.grab_focus()
			return {"ok": true}})
	settings.grab_focus()
	await _host.open_settings()
	assert_true(launcher.has_focus())
	_host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer").pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(settings.has_focus(), "Closing the computer returns to its direct Settings invoker")
	await _host.open_settings()
	settings.disabled = true
	_host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer").pressed.emit()
	await get_tree().process_frame
	assert_true(_host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer").has_focus(), "An unavailable invoker falls back to the computer caret")
	settings.disabled = false
	settings.grab_focus()
	await _host.open_settings()
	_host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer").pressed.emit()
	var sheet := Button.new()
	_host.add_child(sheet)
	sheet.grab_focus()
	await get_tree().process_frame
	assert_true(sheet.has_focus(), "Closing must not steal focus from a newly opened sheet")
	get_tree().current_scene = prior_scene
	_host.reparent(self)

func test_computer_apps_remain_and_duplicate_scene_commands_are_removed() -> void:
	for name: String in ["Settings", "Backup", "Save", "Load", "Apps", "Contacts", "ComputerHome"]:
		assert_false(_host.has_node("SceneControlsLayer/Surface/Controls/" + name))
	await _host._invoke("apps")
	assert_eq(_actions.calls, ["apps"])
	assert_null(_host.find_child("Pause", true, false))
	assert_null(_host.find_child("Start", true, false))
	assert_false(_host.is_computer_open())
	assert_false(get_tree().paused)


func test_caret_is_within_bar_separate_from_save_and_outside_computer_and_challenge() -> void:
	var caret: Button = _host.get_node("SceneControlsLayer/Surface/Controls/CheckComputer")
	assert_true(caret.get_rect().is_equal_approx(Rect2(250.2857, 608, 48, 48)))
	assert_eq(caret.get_rect().end.y, 656.0, "tag body ends at Save target; paint bridges its four-pixel inset")
	assert_false(caret.get_rect().intersects(Rect2(1280.0 / 7, 656, 1280.0 / 7, 64)))
	assert_eq(caret.text, "", "pictogram has no font baseline offset")
	assert_false(caret.get_global_rect().intersects(_host.get_challenge_mount().get_global_rect()))
	assert_false(caret.get_global_rect().intersects(_host.get_computer_mount().get_global_rect()))
	var board := Control.new()
	board.size = Vector2(960, 656)
	_host.get_challenge_mount().add_child(board)
	assert_eq(board.scale, Vector2.ONE * (928.0 / 960.0))

func test_repeated_computer_state_retains_theme_and_independent_mount_visibility() -> void:
	_host.set_computer_open(true)
	var controls: Control = _host.get_node("SceneControlsLayer/Surface/Controls")
	var presentation: Theme = controls.theme
	var refreshes: int = _host.presentation_refreshes
	_host.set_computer_open(true)
	assert_eq(_host.presentation_refreshes, refreshes)
	assert_same(controls.theme, presentation)
	_host.set_computer_content_visible(true)
	_host.set_computer_open(true)
	assert_true(_host.get_computer_mount().visible)
	assert_false(_host.get_challenge_mount().visible)
	_host.set_computer_content_visible(false)
	assert_true(_host.get_challenge_mount().visible)
	_host.set_computer_open(false)
	assert_false(_host.get_challenge_mount().visible)
	presentation = controls.theme
	_host.set_computer_open(false)
	assert_same(controls.theme, presentation)

func test_thought_focus_follows_the_current_offer_and_enabled_choices() -> void:
	var yes: Button = _host.get_node("SceneControlsLayer/Surface/ThoughtYes")
	var scroll: ScrollContainer = _host.get_node("SceneControlsLayer/Surface/ThoughtOptions")
	var choices := scroll.get_node("Options")
	assert_eq(_host.get_thought_controls(), [])
	yes.show()
	yes.disabled = false
	assert_eq(_host.get_thought_controls(), [yes])
	yes.disabled = true
	assert_eq(_host.get_thought_controls(), [])
	yes.hide()
	scroll.show()
	var first := Button.new()
	var second := Button.new()
	choices.add_child(first)
	choices.add_child(second)
	assert_eq(_host.get_thought_controls(), [first, second])
	first.disabled = true
	assert_eq(_host.get_thought_controls(), [second])
	second.free()
	first.disabled = false
	assert_eq(_host.get_thought_controls(), [first])
	scroll.hide()
	assert_eq(_host.get_thought_controls(), [])
