extends RefCounted

const MASTER := "res://tests/fixtures/dialogic/retained_playback.dtl"
const ENDING_RECORDS := {"ending.alone": {"ending_id": "ending.alone", "role": "primary",
	"timeline_id": "fixture.ending", "label": "ending.alone.normal"}}

static var _lines := FileAccess.get_file_as_string(MASTER).split("\n")

static func get_entry(entry_id: String, locale: String = "en") -> Dictionary:
	if not _lines.has("label " + entry_id):
		return DialogicEntryManifest.resolve_entry({"entries": []}, entry_id, locale)
	return {"ok": true, "value": {"entry_id": entry_id, "locale": "en", "requested_locale": locale,
		"label": entry_id, "path": MASTER, "used_fallback": locale not in ["", "en"]}}

static func get_path_for_id(timeline_id: String) -> Dictionary:
	if timeline_id not in ["hospital.faint", "fixture.ending", "fixture.pause"]:
		return {"ok": false, "code": &"unknown_timeline_id"}
	return {"ok": true, "value": {"path": MASTER}}
