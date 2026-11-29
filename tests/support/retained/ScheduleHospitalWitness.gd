extends RefCounted

static func receipt(action_id: String, source_receipt_id: String, source_day: int) -> Dictionary:
	return {
		"kind": "sylvia_hospital_witness", "resolution_kind": "schedule_done",
		"schedule_entry_id": "schedule_entry." + action_id, "action_id": action_id,
		"source_receipt_id": source_receipt_id, "hospital_miss_ordinal": 0,
		"care_followup_day": source_day + 1, "care_followup_entry_id": "care.sylvia.day%d" % (source_day + 1),
		"affection_delta": 2, "dark_delta": 1, "attitude": "fixated",
		"tier_transition": "advance_one_or_stay_love",
	}
