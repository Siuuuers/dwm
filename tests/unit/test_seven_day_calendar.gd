extends GutTest

const CALENDAR := preload("res://scripts/domain/contact/SevenDayCalendar.gd")
const CATALOG := preload("res://scripts/data/DataCatalog.gd")

# Independently transcribed from approved fixed-calendar and ending rules.
const ORDINARY_FRIENDS := ["lavinia", "sylvia", "priscilla", "lavinia", "priscilla", "sylvia"]
const SOLO_ORDERS := [["priscilla", "sylvia"], ["priscilla", "lavinia"],
	["lavinia", "sylvia"], ["priscilla", "sylvia"],
	["lavinia", "sylvia"], ["priscilla", "lavinia"]]
const FRIEND_DAYS := {"priscilla": [1, 2, 4, 6], "lavinia": [2, 3, 5, 6], "sylvia": [1, 3, 4, 5]}

@onready var GameState: Node = get_node("/root/GameState")

func before_each() -> void:
	GameState.reset_game()

func test_all_twelve_solo_windows_and_round_orders_match_each_live_facade() -> void:
	var catalog := CATALOG.new()
	var before: Dictionary = GameState.capture_restore_state().value.backup
	for day: int in range(1, 7):
		assert_eq(CALENDAR.solo_order(day), SOLO_ORDERS[day - 1])
		assert_false(ORDINARY_FRIENDS[day - 1] in CALENDAR.solo_order(day),
			"ordinary and invitation messages belong to different threads that day")
		assert_eq(catalog.get_daily_contact_message_order(day), SOLO_ORDERS[day - 1])
	for friend: String in FRIEND_DAYS:
		assert_eq(CALENDAR.solo_days_for(friend), FRIEND_DAYS[friend])
		assert_eq(catalog.get_invitation_days_for_friend(friend), FRIEND_DAYS[friend])
	assert_eq(catalog.get_invitation_days(), FRIEND_DAYS)
	assert_eq(GameState.capture_restore_state().value.backup, before, "calendar queries never mutate the run")

func test_group_windows_are_exact_and_do_not_create_a_third_solo() -> void:
	var catalog := CATALOG.new()
	assert_eq(CALENDAR.group_days(), [2, 6])
	assert_eq(catalog.get_group_invitation_days(), [2, 6])
	for day: int in range(0, 9):
		assert_eq(CALENDAR.is_group_day(day), day in [2, 6])

func test_day7_ending_delivery_remains_separate_from_ordinary_and_dating_windows() -> void:
	var ending_order := ["priscilla", "lavinia", "sylvia"]
	assert_eq(CALENDAR.solo_order(7), [])
	assert_eq(CALENDAR.ordinary_friend(7), "")
	assert_eq(CALENDAR.contact_round_order(7), ending_order)
	assert_eq(CATALOG.new().get_daily_contact_message_order(7), ending_order)
func test_calendar_results_are_detached_and_default_facades_use_the_active_day() -> void:
	var catalog := CATALOG.new()
	var order: Array = CALENDAR.solo_order(1)
	order[0] = "foreign"
	var ending_order: Array = CALENDAR.contact_round_order(7)
	ending_order.clear()
	var groups: Array = catalog.get_group_invitation_days()
	groups.append(7)
	var days: Dictionary = catalog.get_invitation_days()
	days.priscilla.clear()
	assert_eq(CALENDAR.solo_order(1), ["priscilla", "sylvia"])
	assert_eq(CALENDAR.contact_round_order(7), ["priscilla", "lavinia", "sylvia"])
	assert_eq(catalog.get_invitation_days(), FRIEND_DAYS)
	GameState._lifecycle_set_playing_day(5)
	assert_eq(catalog.get_daily_contact_message_order(), ["lavinia", "sylvia"])

func test_invalid_calendar_queries_never_fabricate_an_invitation_or_ordinary_choice() -> void:
	var catalog := CATALOG.new()
	for day: int in [0, 8, 99]:
		assert_eq(CALENDAR.solo_order(day), [])
		assert_eq(CALENDAR.contact_round_order(day), [])
		assert_eq(CALENDAR.ordinary_friend(day), "")
		assert_eq(catalog.get_daily_contact_message_order(day), ["priscilla", "sylvia"],
			"the catalog's existing invalid-target convention uses the current active day")
	assert_eq(CALENDAR.solo_days_for("foreign"), [])
	assert_eq(catalog.get_invitation_days_for_friend("foreign"), [])
	for day: int in range(1, 8):
		assert_eq(catalog.get_contact_message_order_or_fallback(day), CALENDAR.contact_round_order(day))
	assert_eq(catalog.get_contact_message_order_or_fallback(8), ["priscilla", "sylvia"],
		"the presentation facade also retains current-day fallback")
