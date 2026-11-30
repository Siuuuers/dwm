class_name SevenDayCalendar
extends RefCounted

const SOLO_ORDER_BY_DAY := {
	1: ["priscilla", "sylvia"],
	2: ["priscilla", "lavinia"],
	3: ["lavinia", "sylvia"],
	4: ["priscilla", "sylvia"],
	5: ["lavinia", "sylvia"],
	6: ["priscilla", "lavinia"],
}

const GROUP_DAYS: Array[int] = [2, 6]


static func is_solo_day(friend_id: String, day: int) -> bool:
	return SOLO_ORDER_BY_DAY.has(day) and friend_id in SOLO_ORDER_BY_DAY[day]


static func is_group_day(day: int) -> bool:
	return day in GROUP_DAYS
