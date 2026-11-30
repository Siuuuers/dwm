extends "res://tests/support/RetainedPlaybackCatalog.gd"

const PRIOR := preload("res://tests/support/RetainedPlaybackCatalog.gd")
const PATH := "res://tests/fixtures/dialogic/solo_authored_selector.dtl"
const ENTRIES := [
	"dating.solo.priscilla.day1.pre_challenge",
	"dating.solo.priscilla.day1.post_challenge",
]

static func get_entry(entry_id: String, locale: String = "") -> Dictionary:
	if entry_id not in ENTRIES: return PRIOR.get_entry(entry_id, locale)
	return {"ok": true, "value": {"entry_id": entry_id, "locale": "en", "requested_locale": locale,
		"path": PATH, "label": entry_id, "used_fallback": locale not in ["", "en"]}}
