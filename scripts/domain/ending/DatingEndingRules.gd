class_name DatingEndingRules
extends RefCounted


const CANONICAL_ENDING_IDS: Array[String] = [
	"ending.alone",
	"ending.priscilla.sweet", "ending.priscilla.dark", "ending.priscilla.observation",
	"ending.lavinia.sweet", "ending.lavinia.dark", "ending.lavinia.observation",
	"ending.sylvia.sweet", "ending.sylvia.dark",
	"ending.sylvia.special", "ending.priscilla_lavinia",
]
const POSTSCRIPT_IDS: Array[String] = ["ending.lavinia.observation", "ending.priscilla.observation"]
const HOSPITAL_INPUT_KEYS: Array[String] = [
	"condition_effect_ids", "day", "health", "pressure",
	"scheduled_date_outcomes", "transaction_id",
]
const DATE_OUTCOME_KEYS: Array[String] = ["action_id", "friend_ids", "outcome"]
const DATE_OUTCOMES: Array[String] = [
	"attended", "not_attended", "prevented_by_fainting", "cancelled_by_fainting",
]
const FAINTING_LOST_OUTCOMES: Array[String] = ["prevented_by_fainting", "cancelled_by_fainting"]
const HOSPITAL_RECOVERED_HEALTH := 6
const HOSPITAL_RECOVERED_PRESSURE := 3

const VALID_PRIMARY_IDS: Array[String] = [
	"ending.alone",
	"ending.priscilla.sweet", "ending.priscilla.dark",
	"ending.lavinia.sweet", "ending.lavinia.dark",
	"ending.sylvia.sweet", "ending.sylvia.dark", "ending.sylvia.special",
]
const ENDING_PLAN_KEYS: Array[String] = ["epilogue_id", "playback_stage", "primary_id"]
const PLAYBACK_STAGES: Array[String] = ["PRIMARY_PENDING", "PRIMARY_PLAYED", "EPILOGUE_PLAYED", "GALLERY_RECORDED"]

static func validate_ending_plan(plan: Dictionary) -> Dictionary:
	if not _keys_match(plan, ENDING_PLAN_KEYS):
		return {"ok": false, "code": &"invalid_ending_plan", "message": "ending plan keys must be exactly " + str(ENDING_PLAN_KEYS)}
	if str(plan["primary_id"]) not in VALID_PRIMARY_IDS:
		return {"ok": false, "code": &"invalid_ending_plan", "message": "unknown or non-primary ending id: " + str(plan["primary_id"])}
	var epilogue: Variant = plan["epilogue_id"]
	if epilogue != null and str(epilogue) != "ending.priscilla_lavinia":
		return {"ok": false, "code": &"invalid_ending_plan", "message": "epilogue must be null or ending.priscilla_lavinia"}
	if str(plan["playback_stage"]) not in PLAYBACK_STAGES:
		return {"ok": false, "code": &"invalid_ending_plan", "message": "unknown playback stage: " + str(plan["playback_stage"])}
	return {"ok": true, "code": &"ok"}

static func resolve_postscript(input: Dictionary) -> Dictionary:
	if not _keys_match(input, ["lavinia", "priscilla"]):
		return {"ok": false, "code": &"invalid_postscript_input", "message": "keys must be exactly [lavinia, priscilla]"}
	var unlocked: Array[String] = []
	for friend: String in ["lavinia", "priscilla"]:
		var pairing: Variant = input[friend]
		if typeof(pairing) != TYPE_DICTIONARY or not _keys_match(pairing, ["board_mastery", "observer_behaviour"]):
			return {"ok": false, "code": &"invalid_postscript_input", "message": friend + " needs board_mastery and observer_behaviour"}
		if typeof(pairing["board_mastery"]) != TYPE_BOOL or typeof(pairing["observer_behaviour"]) != TYPE_BOOL:
			return {"ok": false, "code": &"invalid_postscript_input", "message": friend + " signals must be booleans"}
		if pairing["board_mastery"] and pairing["observer_behaviour"]:
			unlocked.append("ending.%s.observation" % friend)
	unlocked.sort()
	return {"ok": true, "code": &"ok", "value": {"unlocked_ids": unlocked}}


static func _keys_match(value: Dictionary, expected: Array[String]) -> bool:
	return value.size() == expected.size() and value.has_all(expected)


static func resolve_hospital_outcome(input: Dictionary) -> Dictionary:
	var shape_error := _validate_hospital_input(input)
	if shape_error != "":
		return {"ok": false, "code": &"invalid_hospital_input", "message": shape_error}
	var skipped: Array[String] = []
	for raw: Variant in input["scheduled_date_outcomes"]:
		var outcome := raw as Dictionary
		if str(outcome["outcome"]) not in FAINTING_LOST_OUTCOMES:
			continue
		var friend_ids: Array = outcome["friend_ids"]
		if friend_ids.size() == 1 and str(friend_ids[0]) == "sylvia":
			skipped.append(str(outcome["action_id"]))
	skipped.sort()
	return {
		"ok": true,
		"code": &"ok",
		"value": {
			"health": HOSPITAL_RECOVERED_HEALTH,
			"pressure": HOSPITAL_RECOVERED_PRESSURE,
			"condition_effect_ids": [],
			"hospital_skipped_sylvia_solo_count_delta": skipped.size(),
		},
		"receipt": {
			"transaction_id": str(input["transaction_id"]),
			"kind": "hospital_outcome",
			"day": int(input["day"]),
			"skipped_action_ids": skipped,
		},
	}


static func _validate_hospital_input(input: Dictionary) -> String:
	if not _keys_match(input, HOSPITAL_INPUT_KEYS):
		return "hospital input keys must be exactly " + str(HOSPITAL_INPUT_KEYS)
	if typeof(input["day"]) != TYPE_INT:
		return "day must be an integer"
	if typeof(input["health"]) != TYPE_INT or typeof(input["pressure"]) != TYPE_INT:
		return "health and pressure must be integers"
	if typeof(input["condition_effect_ids"]) != TYPE_ARRAY:
		return "condition_effect_ids must be an array"
	if str(input["transaction_id"]).is_empty():
		return "transaction_id must be nonempty"
	if typeof(input["scheduled_date_outcomes"]) != TYPE_ARRAY:
		return "scheduled_date_outcomes must be an array"
	for raw: Variant in input["scheduled_date_outcomes"]:
		if typeof(raw) != TYPE_DICTIONARY:
			return "each scheduled outcome must be an object"
		var outcome := raw as Dictionary
		if not _keys_match(outcome, DATE_OUTCOME_KEYS):
			return "scheduled outcome keys must be exactly " + str(DATE_OUTCOME_KEYS)
		if str(outcome["outcome"]) not in DATE_OUTCOMES:
			return "unknown outcome: " + str(outcome["outcome"])
		if typeof(outcome["friend_ids"]) != TYPE_ARRAY or (outcome["friend_ids"] as Array).is_empty():
			return "friend_ids must be a nonempty array"
		var friend_ids: Array = outcome["friend_ids"]
		if friend_ids.size() == 2:
			if [str(friend_ids[0]), str(friend_ids[1])] != ["priscilla", "lavinia"]:
				return "a group outcome must name the canonical sorted priscilla+lavinia pair"
		elif friend_ids.size() != 1:
			return "an outcome names one friend (solo) or the canonical pair (group)"
		if str(outcome["action_id"]).is_empty():
			return "action_id must be nonempty"
	return ""
