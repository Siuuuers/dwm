extends GutTest

const CALENDAR := preload("res://scripts/domain/contact/SevenDayCalendar.gd")
const FRIEND_DAYS := {"priscilla": [1, 2, 4, 6], "lavinia": [2, 3, 5, 6], "sylvia": [1, 3, 4, 5]}

func test_historical_attempt_slots_retain_their_solo_and_group_days() -> void:
	for day: int in range(0, 9):
		assert_eq(CALENDAR.is_group_day(day), day in [2, 6])
		for friend: String in FRIEND_DAYS:
			assert_eq(CALENDAR.is_solo_day(friend, day), day in FRIEND_DAYS[friend])
	assert_false(CALENDAR.is_solo_day("foreign", 1))
