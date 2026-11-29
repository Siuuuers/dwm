extends GutTest

const RULES := preload("res://scripts/domain/relationship/ProvisionalProgressionRules.gd")

var rules: RefCounted


func before_each() -> void:
	rules = RULES.new()


func test_perfect_reasons_preserve_order_and_are_detached_from_the_board() -> void:
	var reasons := ["efficiency_gte_100", "no_flag"]
	var result: Dictionary = rules.resolve_scene_response("dating.solo.priscilla.day4", "perfect", "foresight", reasons)
	assert_true(result.ok)
	reasons.reverse()
	assert_eq(result.value.perfect_reasons, ["efficiency_gte_100", "no_flag"])
	assert_eq(rules.resolve_scene_response("dating.solo.priscilla.day4", "perfect", "foresight", reasons).code,
		&"invalid_dating_perfect_reasons")


func test_pair_form_uses_unwitnessed_pool_then_all_four_without_mutating_profile_input() -> void:
	var witnessed: Array[String] = ["ambiguous_sweet"]
	var result: Dictionary = rules.select_pair_form(witnessed, 0)

	assert_true(result.get("ok", false), str(result))
	assert_eq(result.value.form, "ambiguous_dark")
	assert_eq(result.value.eligible_pool, ["ambiguous_dark", "love_sweet", "love_dark"])
	assert_eq(witnessed, ["ambiguous_sweet"])

	result = rules.select_pair_form(RULES.PAIR_FORMS.duplicate(), 3)
	assert_true(result.get("ok", false), str(result))
	assert_eq(result.value.eligible_pool, RULES.PAIR_FORMS)
	assert_eq(result.value.form, "love_dark")


func test_progression_runs_once_only_at_attended_unsuperseded_provisional_windows() -> void:
	var input := {
		"window_id": "dating.solo.priscilla.day4",
		"event_id": "date-event-4-p",
		"friend_id": "priscilla",
		"attended": true,
		"hospital_superseded": false,
		"current_state": "friend",
		"relational_momentum": 4,
		"response_qualifies": true,
		"committed_event_ids": [],
	}
	var advanced: Dictionary = rules.evaluate_progression(input)

	assert_true(advanced.get("ok", false), str(advanced))
	assert_true(advanced.value.evaluated)
	assert_eq(advanced.value.previous_state, "friend")
	assert_eq(advanced.value.state, "ambiguous")
	assert_eq(advanced.value.commit_event_id, "date-event-4-p")

	input.current_state = "ambiguous"
	input.relational_momentum = 7
	input.committed_event_ids = ["date-event-4-p"]
	var replay: Dictionary = rules.evaluate_progression(input)
	assert_true(replay.get("ok", false), str(replay))
	assert_false(replay.value.evaluated)
	assert_eq(replay.value.state, "ambiguous")
	assert_eq(replay.value.reason, "already_evaluated")

	input.relational_momentum = 8
	input.event_id = "date-event-6-p"
	input.window_id = "dating.solo.priscilla.day6"
	input.committed_event_ids = []
	var love: Dictionary = rules.evaluate_progression(input)
	assert_true(love.get("ok", false), str(love))
	assert_eq(love.value.state, "love")

	input.event_id = "date-event-5-s"
	input.window_id = "dating.solo.sylvia.day5"
	input.friend_id = "sylvia"
	input.current_state = "friend"
	input.hospital_superseded = true
	var superseded: Dictionary = rules.evaluate_progression(input)
	assert_true(superseded.get("ok", false), str(superseded))
	assert_false(superseded.value.evaluated)
	assert_eq(superseded.value.reason, "hospital_superseded")

	input.hospital_superseded = false
	input.window_id = "dating.solo.sylvia.day3"
	var closed: Dictionary = rules.evaluate_progression(input)
	assert_true(closed.get("ok", false), str(closed))
	assert_false(closed.value.evaluated)
	assert_eq(closed.value.reason, "not_progression_window")


func test_each_fixed_valve_requires_its_own_starting_tier_and_affection_threshold() -> void:
	for friend: String in ["priscilla", "lavinia", "sylvia"]:
		var days: Array = {"priscilla": [4, 6], "lavinia": [5, 6], "sylvia": [4, 5]}[friend]
		var input := {"window_id": "dating.solo.%s.day%d" % [friend, days[0]], "event_id": "third:" + friend,
			"friend_id": friend, "attended": true, "hospital_superseded": false, "current_state": "friend",
			"relational_momentum": 3, "response_qualifies": true, "committed_event_ids": []}
		assert_eq(rules.evaluate_progression(input).value.state, "friend")
		input["relational_momentum"] = 4
		assert_eq(rules.evaluate_progression(input).value.state, "ambiguous")
		input["current_state"] = "ambiguous"
		input["relational_momentum"] = 20
		assert_eq(rules.evaluate_progression(input).value.state, "ambiguous", "an earlier Hospital promotion cannot move Love into the third valve")
		input["window_id"] = "dating.solo.%s.day%d" % [friend, days[1]]
		input["event_id"] = "fourth:" + friend
		input["current_state"] = "friend"
		assert_eq(rules.evaluate_progression(input).value.state, "friend", "the fourth valve cannot repair the third")
		input["current_state"] = "ambiguous"
		input["relational_momentum"] = 7
		assert_eq(rules.evaluate_progression(input).value.state, "ambiguous")
		input["relational_momentum"] = 8
		assert_eq(rules.evaluate_progression(input).value.state, "love")
		input["response_qualifies"] = false
		assert_eq(rules.evaluate_progression(input).value.state, "ambiguous")

func test_already_committed_valve_never_revises_its_historical_tier() -> void:
	var input := {"window_id": "dating.solo.sylvia.day4", "event_id": "historical-valve",
		"friend_id": "sylvia", "attended": true, "hospital_superseded": false, "current_state": "love",
		"relational_momentum": 7, "response_qualifies": true, "committed_event_ids": ["historical-valve"]}
	var before := input.duplicate(true)
	var result: Dictionary = rules.evaluate_progression(input)
	assert_true(result.ok)
	assert_false(result.value.evaluated)
	assert_eq(result.value.state, "love")
	assert_eq(result.value.reason, "already_evaluated")
	assert_eq(input, before)
