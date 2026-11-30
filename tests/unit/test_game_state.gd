extends "res://addons/gut/test.gd"
# GameState unit tests (prompt_docs/requirements/verification.md).

const PERMANENT_PROFILE_KEYS := ["settings", "audio_state", "seen_endings"]
const IDENTITY_ISSUER := preload("res://scripts/application/desktop/DesktopIdentityNonceIssuer.gd")
const FAKE_ISSUER_ROOT := preload("res://tests/support/FakeDesktopIssuerRootStore.gd")

const GAME_STATE_SCRIPT := preload("res://autoload/GameState.gd")
@onready var GameState: GAME_STATE_SCRIPT = get_node("/root/GameState")
var _identity_issuer: RefCounted

func before_each() -> void:
	GameState.reset_game()
	GameState.set("_identity_issuer", null)
	_identity_issuer = IDENTITY_ISSUER.new()
	assert_true(_identity_issuer.configure(
		FAKE_ISSUER_ROOT.new("55".repeat(32), 1)).get("ok", false))
	assert_true(GameState.configure_identity_issuer(_identity_issuer).get("ok", false))


func test_reset_game_initial_values() -> void:
	assert_eq(GameState.day, 1)
	assert_eq(GameState.money, 0)
	assert_eq(GameState.coins, 0)
	assert_eq(GameState.penalty_points_today, 0)
	assert_eq(GameState.get_stat("pressure"), 3)
	assert_eq(GameState.get_stat("health"), 6)
	assert_eq(GameState.get_stat("motivation"), 7)


func test_run_serializer_excludes_permanent_profile_keys() -> void:
	var run_save: Dictionary = GameState.capture_run_gameplay()
	for key: String in PERMANENT_PROFILE_KEYS:
		assert_false(run_save.has(key), "run serializer still owns %s" % key)


func test_reset_game_does_not_change_profile() -> void:
	var profile := get_tree().root.get_node_or_null("ProfileManager")
	assert_not_null(profile)
	if profile == null:
		return
	var before: Dictionary = profile.get_profile_snapshot()
	GameState.reset_game()
	assert_eq(profile.get_profile_snapshot(), before)


func test_change_stat_clamps() -> void:
	GameState.change_stat("pressure", 100)
	assert_eq(GameState.get_stat("pressure"), 12, "pressure clamps to 12")
	GameState.change_stat("pressure", -100)
	assert_eq(GameState.get_stat("pressure"), 0, "pressure clamps to 0")
	GameState.change_stat("health", -100)
	assert_eq(GameState.get_stat("health"), -2, "health clamps to -2")
	GameState.change_stat("motivation", 100)
	assert_eq(GameState.get_stat("motivation"), 7, "motivation clamps to 7")


func test_display_conversions() -> void:
	GameState.change_stat("pressure", 100)
	assert_eq(GameState.get_stat_display_value("pressure"), 9, "pressure display clamps 0..9")
	GameState.set_stat("health", -2)
	assert_eq(GameState.get_stat_display_value("health"), 0, "negative health displays 0")


func test_money_overdraft_rules() -> void:
	assert_true(GameState.change_money(-100), "spend from 0 clamps to -30")
	assert_eq(GameState.money, -30, "money floor -30")
	assert_false(GameState.can_spend_money(1), "cannot spend while negative")
	GameState.change_money(50)
	assert_eq(GameState.money, 20)


func test_coin_spending_blocks_when_insufficient() -> void:
	assert_false(GameState.can_spend_coins(1), "no coins to spend")
	GameState.change_coins(3)
	assert_true(GameState.try_spend_coins(2))
	assert_eq(GameState.coins, 1)
	assert_false(GameState.try_spend_coins(5), "cannot overspend coins")



func test_round_floor_defaults() -> void:
	assert_eq(GameState.minesweeper_round_floor, 0)
	assert_eq(GameState.minesweeper_rounds_left, 2)
	assert_eq(GameState.get_minesweeper_display_rounds_left(), 2)
	assert_eq(GameState.get_minesweeper_display_rounds_max(), 2)
	assert_eq(GameState.get_minesweeper_total_playable_rounds(), 2)


func test_two_app_rounds_without_supportz() -> void:
	assert_true(GameState.can_start_minesweeper_app_round())
	GameState.start_minesweeper_app_round("beginner")
	assert_eq(GameState.get_minesweeper_display_rounds_left(), 1)
	GameState.finish_minesweeper_app_round({"context": "app", "difficulty": "beginner", "outcome": "cleared"})
	GameState.start_minesweeper_app_round("beginner")
	assert_eq(GameState.get_minesweeper_display_rounds_left(), 0)
	GameState.finish_minesweeper_app_round({"context": "app", "difficulty": "beginner", "outcome": "cleared"})
	assert_false(GameState.can_start_minesweeper_app_round(), "cannot start a third without Supportz")


func test_one_supportz_gives_three_rounds() -> void:
	GameState.change_minesweeper_round_floor(-1)
	assert_eq(GameState.minesweeper_round_floor, -1)
	assert_eq(GameState.get_minesweeper_total_playable_rounds(), 3)
	assert_eq(GameState.get_minesweeper_display_rounds_max(), 2, "denominator unchanged")


func test_three_supportz_caps_floor() -> void:
	for i in range(5):
		GameState.change_minesweeper_round_floor(-1)
	assert_eq(GameState.minesweeper_round_floor, -3, "floor never below -3")
	assert_eq(GameState.get_minesweeper_total_playable_rounds(), 5)


# ---- Conditions ----
func test_hospital_recovery() -> void:
	GameState.set_stat("health", -2)
	GameState.set_stat("pressure", 12)
	GameState.pending_hospital = true
	GameState.apply_hospital_recovery_and_advance_day()
	assert_eq(GameState.get_stat("health"), 6)
	assert_eq(GameState.get_stat("pressure"), 3)
	assert_false(GameState.pending_hospital)


# ---- Save whitelist ----
func test_save_dict_is_json_safe() -> void:
	var d := GameState.capture_run_gameplay()
	assert_true(d is Dictionary)
	var json := JSON.stringify(d)
	assert_true(json.length() > 0, "save dict stringifies as JSON")
	var reparsed := JSON.new()
	assert_eq(reparsed.parse(json), OK, "save dict round-trips through JSON")


func test_restoring_scene_gameplay_preserves_money_and_round_floor() -> void:
	GameState.change_money(45)
	GameState.change_minesweeper_round_floor(-2)
	var d := GameState.capture_run_gameplay()
	GameState.reset_game()
	GameState._apply_gameplay_silent(d)
	assert_eq(GameState.money, 45)
	assert_eq(GameState.minesweeper_round_floor, -2)


# ---- minesweeper_rng_seed persistence (CONTRACTS §2 / §6) ----
func test_save_whitelist_includes_rng_seed() -> void:
	GameState.reset_game()
	var d := GameState.capture_run_gameplay()
	assert_true(d.has("minesweeper_rng_seed"), "rng_seed is in the save whitelist")


func test_rng_seed_round_trips_through_save() -> void:
	GameState.reset_game()
	GameState.minesweeper_rng_seed = 123456789
	var d := GameState.capture_run_gameplay()
	GameState.reset_game()
	GameState._apply_gameplay_silent(d)
	assert_eq(GameState.minesweeper_rng_seed, 123456789, "seed persists across save/load")


func test_contacts_bag_resets_to_stateless_defaults() -> void:
	GameState.reset_game()
	assert_eq(int(GameState.contacts["next_sequence"]), 1)
	assert_eq((GameState.contacts["messages"]["priscilla"] as Array).size(), 0)
	assert_eq(GameState.contacts["schema_version"], 2)


func test_identity_issuer_configuration_is_exact_and_replacement_fails() -> void:
	var replay: Dictionary = GameState.configure_identity_issuer(_identity_issuer)
	assert_true(replay.get("ok", false), str(replay))
	assert_true(replay["value"]["already_configured"])
	assert_eq(replay["value"]["issuer_instance_id"], _identity_issuer.get_instance_id())
	var other: RefCounted = IDENTITY_ISSUER.new()
	assert_true(other.configure(FAKE_ISSUER_ROOT.new("66".repeat(32), 1)).get("ok", false))
	assert_false(GameState.configure_identity_issuer(other).get("ok", true))
	assert_same(GameState.get("_identity_issuer"), _identity_issuer)


func test_run_snapshot_owns_nested_gameplay_at_capture() -> void:
	var board := {"cells": [1, 2]}
	assert_true(GameState.store_dating_challenge_state(board).ok)
	var captured := GameState.capture_run_snapshot_input()
	assert_same(captured.gameplay.route_context.active_dating_challenge, board)
	assert_true(GameState.store_dating_challenge_state({"cells": [1, 2, 3]}).ok)
	assert_eq(captured.gameplay.route_context.active_dating_challenge.cells, [1, 2])
	assert_true(board.cells.is_read_only())
	assert_eq(GameState.capture_dating_challenge_state().value.cells, [1, 2, 3])
