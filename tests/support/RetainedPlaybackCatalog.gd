extends RefCounted

const MASTER := "res://tests/fixtures/dialogic/retained_playback.dtl"
const ENTRY_IDS := ["contact.ordinary.lavinia.day1", "dating.group.priscilla_lavinia.day2.post_challenge",
	"hospital.faint.day3", "ending.alone.normal", "ending.alone.dark_mode", "ending.priscilla.observer.full"]
const ENDING_RECORDS := {"ending.alone": {"ending_id": "ending.alone", "role": "primary",
	"timeline_id": "fixture.ending", "label": "ending.alone.normal"}}

static func get_entry(entry_id: String, locale: String = "en") -> Dictionary:
	if entry_id not in ENTRY_IDS:
		return DialogicEntryManifest.resolve_entry({"entries": []}, entry_id, locale)
	return {"ok": true, "value": {"entry_id": entry_id, "locale": "en", "requested_locale": locale,
		"label": entry_id, "path": MASTER, "used_fallback": locale not in ["", "en"]}}

static func get_path_for_id(timeline_id: String) -> Dictionary:
	if timeline_id not in ["hospital.faint", "fixture.ending"]:
		return {"ok": false, "code": &"unknown_timeline_id"}
	return {"ok": true, "value": {"path": MASTER}}
