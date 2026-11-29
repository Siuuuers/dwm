extends RefCounted

## Synthetic historical availability for Gallery layout tests only.
static func get_entry(entry_id: String, locale: String = "") -> Dictionary:
	if locale != "en" or entry_id not in ["ending.alone.normal", "ending.alone.dark_mode"]:
		return {"ok": false, "code": &"fixture_entry_unavailable"}
	return {"ok": true, "value": {"path": "res://tests/fixtures/dialogic/retained_playback.dtl",
		"label": entry_id}}
