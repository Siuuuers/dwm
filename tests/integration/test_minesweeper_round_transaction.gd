extends "res://addons/gut/test.gd"
# Desktop board completion publishes the same Contacts the reward candidate recorded.
const STATE_PORT := preload("res://scripts/application/minesweeper/GameStateMinesweeperPort.gd")
const GAME := preload("res://autoload/GameState.gd")

var game_state: Node
var _port: RefCounted
var _gate: ApplicationMutationGate

func before_each() -> void:
	game_state = autofree(GAME.new())
	game_state.reset_game()
	_gate = ApplicationMutationGate.new()
	assert_true(game_state.configure_mutation_gate(_gate).ok)
	_port = STATE_PORT.new(game_state)
	assert_true(_port.configure(_gate).ok)

## Day plus optional extra playable rounds, the canon supportz-equivalent grant.
func _enter_day(day: int, extra_rounds: int = 0) -> void:
	assert_true(game_state.apply_save_dict({"day": day}).get("ok", false), "day must apply")
	for _i: int in range(extra_rounds):
		game_state.change_minesweeper_round_floor(-1)


func _complete_app_round(ordinal: int, outcome: String = "cleared") -> Dictionary:
	var round_id := "run-test:day%d:round-%d" % [game_state.day, ordinal]
	assert_false(game_state.start_minesweeper_app_round("beginner").is_empty())
	var prepared: Dictionary = _port.prepare_complete(
		{"round_id": round_id, "context": "app", "difficulty": "beginner"},
		{"outcome": outcome}, "tx:" + round_id)
	assert_true(prepared.ok, str(prepared))
	if not prepared.ok: return {}
	var lease := _gate.acquire(&"causal_transaction")
	assert_true(lease.ok)
	var committed: Dictionary = _port.commit_desktop_completion(prepared.value.prepared_candidate)
	assert_true(committed.ok, str(committed))
	assert_true(_gate.release(&"causal_transaction", lease.value.token).ok)
	return prepared.value


func _group_state() -> String:
	return str(((game_state.contacts as Dictionary)["group_action"] as Dictionary)["state"])


func _solo_state(friend: String, day: int) -> String:
	var solo: Variant = ((game_state.contacts as Dictionary)["solo_actions"] as Dictionary) \
		.get("solo:%s:day%d" % [friend, day])
	return str((solo as Dictionary)["state"]) if typeof(solo) == TYPE_DICTIONARY else "<absent>"


## The bead's ACCEPTANCE headline. Three app rounds on Day 2: rounds 1-2 build the pair solos
## through the production unlock + bridge ON THE TRANSACTION'S OWN CLONES, and the third commits
## group_action AVAILABLE_UNOPENED with a null inviter and no history, with the receipt naming
## the gactivate transaction the domain actually recorded -- never a port-derived rule.
func test_the_third_day2_round_commits_group_activation_with_its_receipt() -> void:
	_enter_day(2, 1)
	var first := _complete_app_round(1)
	if first.is_empty():
		return
	assert_eq(((first["prepared_domain_receipt"] as Dictionary)["message_transaction_ids"] as Array),
		["offer:priscilla:day2"],
		"round 1 committed and reported the priscilla solo offer the bridge recorded")
	var second := _complete_app_round(2)
	if second.is_empty():
		return
	assert_eq(((second["prepared_domain_receipt"] as Dictionary)["message_transaction_ids"] as Array),
		["offer:lavinia:day2"],
		"round 2 committed and reported the lavinia solo offer")
	assert_eq(_solo_state("priscilla", 2), "AVAILABLE",
		"round 1's committed contacts really carry the priscilla solo")
	assert_eq(_solo_state("lavinia", 2), "AVAILABLE",
		"round 2's committed contacts really carry the lavinia solo")
	assert_eq(_group_state(), "INACTIVE", "no activation before the third round")

	var third := _complete_app_round(3)
	if third.is_empty():
		return

	assert_eq(_group_state(), "AVAILABLE_UNOPENED",
		"the third round's COMMIT carried the activation into live state")
	var group: Dictionary = (game_state.contacts as Dictionary)["group_action"] as Dictionary
	assert_eq(group.get("inviter_id"), null, "canon group offer has no inviter")
	assert_eq(group.get("history_generated"), false, "no history yet")
	var receipt: Dictionary = third["prepared_domain_receipt"] as Dictionary
	assert_eq(str(receipt.get("group_activation_transaction_id", "")), "gactivate:day2",
		"the receipt reports the exact transaction the domain recorded")
	assert_eq((receipt.get("message_transaction_ids", null) as Array), [],
		"round 3 has no daily-message friend, so no offer rides this receipt")
	assert_true((third["prepared_candidate"] as Dictionary).has("contacts"),
		"the committed candidate carried the contacts section")


## Transition 1->2 commits NO activation and reports null -- the overshoot guard.
func test_the_second_round_commits_no_activation_and_reports_null() -> void:
	_enter_day(2, 1)
	var first := _complete_app_round(1)
	if first.is_empty():
		return
	var second := _complete_app_round(2)
	if second.is_empty():
		return
	assert_eq(_group_state(), "INACTIVE", "1->2 is not the activation transition")
	assert_eq((second["prepared_domain_receipt"] as Dictionary).get("group_activation_transaction_id"),
		null, "and the receipt says so")


## Transition 3->4 re-activates nothing: the bridge refuses off the activation round and the
## module refuses a non-INACTIVE group; the fourth receipt reports null.
func test_the_fourth_round_does_not_reactivate() -> void:
	_enter_day(2, 2)
	for ordinal: int in [1, 2, 3]:
		if _complete_app_round(ordinal).is_empty():
			return
	assert_eq(_group_state(), "AVAILABLE_UNOPENED", "the third round activated")

	var fourth := _complete_app_round(4)
	if fourth.is_empty():
		return

	assert_eq(_group_state(), "AVAILABLE_UNOPENED", "the fourth round changed nothing")
	assert_eq((fourth["prepared_domain_receipt"] as Dictionary).get("group_activation_transaction_id"),
		null, "and reported no activation")


## A non-window day never activates, however many rounds run.
func test_a_non_window_day_never_activates() -> void:
	_enter_day(3, 1)
	var third: Dictionary = {}
	for ordinal: int in [1, 2, 3]:
		third = _complete_app_round(ordinal)
		if third.is_empty():
			return
	assert_eq(_group_state(), "INACTIVE", "day 3 is not a group window")
	assert_eq((third["prepared_domain_receipt"] as Dictionary).get("group_activation_transaction_id"),
		null)


## An already-read pair solo blocks activation (solo_already_read) and the receipt reports null.
func test_an_already_read_solo_blocks_activation_with_a_null_receipt() -> void:
	_enter_day(2, 1)
	for ordinal: int in [1, 2]:
		if _complete_app_round(ordinal).is_empty():
			return
	var contacts: Dictionary = (game_state.contacts as Dictionary).duplicate(true)
	(contacts["read_watermarks"] as Dictionary)["priscilla"] = 999
	game_state.contacts = contacts

	var third := _complete_app_round(3)
	if third.is_empty():
		return

	assert_eq(_group_state(), "INACTIVE", "a read solo is no longer an eligible pair offer")
	assert_eq((third["prepared_domain_receipt"] as Dictionary).get("group_activation_transaction_id"),
		null)


## Day 6 is the second canon window, end to end.
func test_the_third_day6_round_commits_group_activation() -> void:
	_enter_day(6, 1)
	var third: Dictionary = {}
	for ordinal: int in [1, 2, 3]:
		third = _complete_app_round(ordinal)
		if third.is_empty():
			return
	assert_eq(_group_state(), "AVAILABLE_UNOPENED", "day 6 activates exactly as day 2 does")
	assert_eq(str((third["prepared_domain_receipt"] as Dictionary).get(
		"group_activation_transaction_id", "")), "gactivate:day6")
