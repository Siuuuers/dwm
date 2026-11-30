extends "res://addons/gut/test.gd"

const GAME_STATE := preload("res://autoload/GameState.gd")

func _game_state() -> Node:
	var owner: Node = GAME_STATE.new()
	autofree(owner)
	owner.reset_game()
	return owner

func test_raw_gameplay_load_does_not_create_a_captured_configuration() -> void:
	var owner := _game_state()
	assert_true(owner.apply_save_dict({"day": 3, "money": 17}).ok)
	assert_false(owner.get_run_configuration().ok)
	assert_eq(owner.day, 3)
	assert_false(owner.to_save_dict().has("dark_mode"))
	assert_false(owner.to_save_dict().has("opening_seen"))
	assert_false(owner.to_save_dict().has("tutorial_seen"))
