class_name DialogicTimelineCatalog
extends RefCounted

const DEFAULT_LOCALE := "en"

static var _entry_document: Dictionary = {}
static var _entries_initialized := false


static func has_timeline_id(_timeline_id: String) -> bool:
	return false


static func get_record(timeline_id: String) -> Dictionary:
	return {"ok": false, "code": &"unknown_timeline_id", "message": timeline_id}


static func get_path_for_id(timeline_id: String) -> Dictionary:
	return get_record(timeline_id)


static func get_timeline_path(_timeline_id: String, _locale: String = "en") -> String:
	return ""


static func _ensure_entries() -> Dictionary:
	if _entries_initialized:
		return {"ok": true}
	var loaded := DialogicEntryManifest.load_default(false)
	if not loaded.get("ok", false):
		return loaded
	var validated := DialogicEntryManifest.validate_document(loaded["value"])
	if not validated.get("ok", false):
		return validated
	_entry_document = loaded["value"]
	_entries_initialized = true
	return {"ok": true}


static func get_entry(entry_id: String, locale: String = "") -> Dictionary:
	var initialized := _ensure_entries()
	if not initialized.get("ok", false):
		return initialized
	var selected := locale
	if selected.is_empty():
		selected = DEFAULT_LOCALE
	return DialogicEntryManifest.resolve_entry(_entry_document, entry_id, selected)


static func has_entry_id(entry_id: String) -> bool:
	return get_entry(entry_id).get("ok", false)


static func get_required_entry_ids() -> Array[String]:
	var ids: Array[String] = []
	var initialized := _ensure_entries()
	if not initialized.get("ok", false):
		return ids
	var records: Array = _entry_document.entries
	for record: Dictionary in records:
		ids.append(str(record["entry_id"]))
	ids.sort()
	return ids


static func get_required_master_paths(locale: String = "en") -> Array[String]:
	var out: Array[String] = []
	for entry_id in get_required_entry_ids():
		var path := str((get_entry(entry_id, locale)["value"] as Dictionary)["path"])
		if not (path in out):
			out.append(path)
	out.sort()
	return out


static func build_validation_report(locale: String = "en") -> Dictionary:
	var paths := get_required_master_paths(locale)
	var missing: Array[String] = []
	for path in paths:
		if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
			missing.append(path)
	return {
		"locale": locale,
		"entry_count": get_required_entry_ids().size(),
		"required_count": paths.size(),
		"existing_count": paths.size() - missing.size(),
		"missing_count": missing.size(),
		"missing": missing,
	}
