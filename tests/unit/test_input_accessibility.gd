extends "res://addons/gut/test.gd"

const REQUIRED_ACTIONS := [
	"ui_accept", "ui_cancel", "ui_up", "ui_down", "ui_left", "ui_right",
	"game_quick_save", "game_quick_load", "game_toggle_board_mode", "game_new_board",
]


var _input: Node


func before_each() -> void:
	_input = get_node("/root/InputManager")
	_input.ensure_default_input_map()


func test_required_actions_exist() -> void:
	for action in REQUIRED_ACTIONS:
		assert_true(InputMap.has_action(action), "input action exists: %s" % action)


func test_make_button_focusable() -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	_input.make_button_focusable(b)
	assert_eq(b.focus_mode, Control.FOCUS_ALL)
	b.free()


func test_focus_first_control_finds_button() -> void:
	var root := Control.new()
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_ALL
	root.add_child(btn)
	add_child(root)
	var found: bool = _input.focus_first_control(root)
	assert_true(found, "focus_first_control finds a focusable button")
	root.queue_free()


func test_rebind_unknown_action_safe() -> void:
	var res: Dictionary = _input.rebind_action("no_such_action", InputEventKey.new())
	assert_false(bool(res["ok"]), "rebinding an unknown action fails safely")


func test_permanent_settings_are_not_owned_by_game_state() -> void:
	var game: Node = autofree(preload("res://autoload/GameState.gd").new())
	assert_false("settings" in game)
	assert_false("audio_state" in game)
	assert_false("seen_endings" in game)
