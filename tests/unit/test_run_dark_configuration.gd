extends "res://addons/gut/test.gd"

const CALENDAR := preload("res://tests/support/retained/CalendarGameplayFixture.gd")

const GAME_STATE := preload("res://autoload/GameState.gd")

func _game_state() -> Node:
	var owner: Node = GAME_STATE.new()
	autofree(owner)
	owner.reset_game()
	return owner

func test_raw_gameplay_load_does_not_create_a_captured_configuration() -> void:
	var owner := _game_state()
	assert_true(CALENDAR.apply(owner, {"day": 3, "money": 17}).ok)
	assert_false(owner.get_run_configuration().ok)
	assert_eq(owner.day, 3)
	assert_false(CALENDAR.capture(owner).has("dark_mode"))
	assert_false(CALENDAR.capture(owner).has("opening_seen"))
	assert_false(CALENDAR.capture(owner).has("tutorial_seen"))
