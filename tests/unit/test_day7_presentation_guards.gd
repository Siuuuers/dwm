extends "res://addons/gut/test.gd"

const BOARD := preload("res://scripts/application/minesweeper/GameStateDesktopBoardPort.gd")
const SHOP := preload("res://tests/support/retained/GameStateMinesweeperShopPort.gd")
const CONTACTS := preload("res://scripts/domain/contact/ContactInvitationState.gd")
const FOLLOWUPS := preload("res://scripts/domain/contact/Day7FollowupState.gd")

class State extends RefCounted:
	var pending := true
	var guard_calls := 0
	var contacts: Dictionary = CONTACTS.make_defaults()
	func require_day7_presentations_complete() -> Dictionary:
		guard_calls += 1
		return {"ok": false, "code": &"day7_presentations_pending"} if pending else {"ok": true}
	func get_stat(_id: String) -> int: return 10

class Dependencies extends RefCounted:
	var mutations := 0
	func issue(_a: StringName) -> Dictionary:
		mutations += 1
		return {"ok": false}
	func fingerprint() -> String: return "fixture"
	func find_record(_a: String) -> Dictionary: return {}
	func verify_issued(_a: Dictionary, _b: StringName) -> Dictionary: return {}
	func derive_child(_a: Dictionary) -> Dictionary:
		mutations += 1
		return {}
	func validate_child(_a: Dictionary) -> Dictionary: return {}
	func record_before_emit(_a: Dictionary) -> Dictionary:
		mutations += 1
		return {}

func test_stale_board_commands_require_presentations_before_any_board_work() -> void:
	var state := State.new()
	var dependency := Dependencies.new()
	var port := BOARD.new()
	assert_true(port.configure(state, dependency, {"run_id": "r", "branch_id": "b",
		"desktop_timeline_generation": 1, "causal_day_instance": "d"}).ok)
	for operation: StringName in [&"reveal", &"set_flag", &"chord", &"begin_debug_preparation", &"complete_round"]:
		assert_eq(port.guard_external(operation).code, &"day7_presentations_pending")
	assert_eq(dependency.mutations, 0)
	var before := state.contacts.duplicate(true)
	for operation: StringName in [&"resume", &"suspend"]:
		assert_true(port.guard_external(operation).ok, "visibility-only restoration may continue")
	assert_eq(state.contacts, before)
	assert_eq(dependency.mutations, 0)
	assert_eq(port.guard_external(&"reveal").code, &"day7_presentations_pending")
	state.pending = false
	assert_true(port.guard_external(&"reveal").ok)

func test_direct_shop_prepare_cannot_bypass_unused_external_guard() -> void:
	var state := State.new()
	var port := SHOP.new()
	assert_true(port.configure(state, {"run_id": "r", "branch_id": "b",
		"desktop_timeline_generation": 1, "causal_day_instance": "d"}).ok)
	assert_eq(port.prepare_purchase({}, {}, "stale", {}).code, &"day7_presentations_pending")
	state.pending = false
	assert_eq(port.prepare_purchase({}, {}, "stale", {}).code, &"invalid_transaction_issuer_receipt")

func _message(friend: String, sequence: int, kind: String = "missed_question", target_day: int = 7) -> Dictionary:
	return {"message_id": "%s:%s:day%d" % [kind, friend, target_day], "sequence": sequence,
		"type": kind, "variant": "default", "target_day": target_day, "parameters": {},
		"visibility": "visible", "transaction_id": "message:" + str(sequence)}

func test_due_query_is_finite_sorted_detached_and_uses_existing_acknowledged_read_law() -> void:
	var state := CONTACTS.make_defaults()
	state.messages.priscilla = [_message("priscilla", 8), _message("priscilla", 2, "nevermind", 3),
		_message("priscilla", 6, "solo_offer")]
	state.messages.lavinia = [_message("lavinia", 4, "judge"), _message("lavinia", 5, "busy")]
	state.messages.lavinia[1]["visibility"] = "superseded_hidden"
	state.messages.sylvia = [_message("sylvia", 3)]
	var before := state.duplicate(true)
	var rows := FOLLOWUPS.pending_day7_followups(state)
	assert_eq(rows.size(), 2)
	assert_eq(rows[0].friend_id, "lavinia")
	assert_eq(rows[1].message.sequence, 8)
	rows[0].message["variant"] = "mutated"
	assert_eq(state, before)
	state.read_watermarks.lavinia = 4
	assert_eq(FOLLOWUPS.pending_day7_followups(state).size(), 1)
	state.read_watermarks.priscilla = 8
	assert_true(FOLLOWUPS.pending_day7_followups(state).is_empty())
