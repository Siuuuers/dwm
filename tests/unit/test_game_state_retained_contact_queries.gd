extends GutTest

const GAME_STATE := preload("res://autoload/GameState.gd")


func _owner() -> Node:
	var owner: Node = autofree(GAME_STATE.new())
	owner.reset_game()
	return owner


func _watch_query_signals(owner: Node) -> Array[String]:
	var observed: Array[String] = []
	owner.friends_changed.connect(func() -> void: observed.append("friends_changed"))
	owner.day_changed.connect(func(_day: int) -> void: observed.append("day_changed"))
	owner.save_relevant_state_changed.connect(
		func() -> void: observed.append("save_relevant_state_changed"))
	return observed


func _missed_query_state(owner: Node) -> Dictionary:
	return {
		"day": owner.day,
		"missed_invitations": owner.missed_invitations.duplicate(true),
	}


func _read_missed(owner: Node, observed: Array[String], friend_id: String,
		target_day: int = -1) -> Dictionary:
	var before := _missed_query_state(owner)
	var signal_count := observed.size()
	var result: Dictionary = owner.get_missed_invitation_for_friend(friend_id, target_day)
	assert_eq(_missed_query_state(owner), before, "missed-invitation lookup is read-only")
	assert_eq(observed.size(), signal_count, "missed-invitation lookup emits no state signals")
	return result


func test_missed_invitation_query_uses_prior_day_filters_and_returns_a_detached_record() -> void:
	var owner := _owner()
	owner._lifecycle_set_playing_day(3)
	owner.missed_invitations = [
		{"friend_id": "priscilla", "source": "solo", "day": 1},
		{"friend_id": "lavinia", "source": "group", "day": 2},
		{"friend_id": "priscilla", "source": "group", "day": 4},
	]
	var observed := _watch_query_signals(owner)

	var default_due := _read_missed(owner, observed, "lavinia")
	assert_eq(default_due, {"friend_id": "lavinia", "source": "group", "day": 2},
		"the default target is the current day and reads only its prior-day miss")
	assert_eq(_read_missed(owner, observed, "priscilla", 2),
		{"friend_id": "priscilla", "source": "solo", "day": 1},
		"an explicit target day reads its own prior-day record")
	assert_eq(_read_missed(owner, observed, "priscilla", 3), {},
		"a record for another invite day does not leak through the target-day filter")
	assert_eq(_read_missed(owner, observed, "sylvia", 3), {},
		"a different friend has no matching miss")

	default_due["source"] = "changed-by-consumer"
	default_due["friend_id"] = "priscilla"
	assert_eq(_read_missed(owner, observed, "lavinia"),
		{"friend_id": "lavinia", "source": "group", "day": 2},
		"mutating a returned record cannot alter the retained miss")
