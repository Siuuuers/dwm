extends "res://tests/support/RetainedPlaybackCatalog.gd"

const PRIOR := preload("res://tests/support/SoloReadingRailTimelineCatalog.gd")
const PATH := "res://tests/fixtures/dialogic/hospital_reading.dtl"
const ENTRIES := ["hospital.faint.day3", "dating.solo.priscilla.day4.pre_challenge",
	"dating.solo.priscilla.day4.post_challenge"]

static func get_entry(entry_id: String, locale: String = "") -> Dictionary:
	if entry_id not in ENTRIES: return PRIOR.get_entry(entry_id, locale)
	return {"ok": true, "value": {"entry_id": entry_id, "locale": "en", "requested_locale": locale,
		"path": PATH, "label": entry_id, "used_fallback": locale not in ["", "en"]}}
