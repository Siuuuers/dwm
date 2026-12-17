class_name LocalizationCatalog
extends RefCounted

static func load_bundle() -> Dictionary:
	var manifest_read := _read_object("res://localization/manifest.json")
	if not manifest_read.get("ok", false): return manifest_read
	var manifest: Dictionary = manifest_read["value"]
	var catalogs := {}
	for record in manifest["locales"]:
		var catalog_read := _read_object("res://localization/" + String(record["ui_file"]))
		if not catalog_read.get("ok", false): return catalog_read
		var catalog: Dictionary = catalog_read.value
		if catalog.get("schema_version") == 3:
			var source: Dictionary = catalogs.get(catalog.get("keys_from"), {})
			var texts: Variant = catalog.get("messages")
			if catalog.get("locale") != record.id or not source.get("messages") is Dictionary \
					or not texts is Array or texts.size() != source.messages.size():
				return {"ok": false, "code": &"invalid_locale_file", "message": record.ui_file}
			var messages := {}
			var index := 0
			for key: String in source.messages:
				messages[key] = texts[index]
				index += 1
			catalog = {"locale": catalog.locale, "schema_version": 2.0, "messages": messages}
		catalogs[record["id"]] = catalog
	return {"ok": true, "value": {"manifest": manifest, "catalogs": catalogs}}

static func _read_object(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {"ok": false, "code": &"localization_file_missing", "message": path}
	var document: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not document is Dictionary: return {"ok": false, "code": &"invalid_locale_file", "message": path}
	return {"ok": true, "value": document}

static func font_paths_for_profile(manifest: Dictionary, profile_id: String) -> Dictionary:
	var profiles := {}
	for record: Dictionary in manifest["font_profiles"]:
		profiles[record["id"]] = record
	if not profiles.has(profile_id):
		return {"ok": false, "code": &"unknown_font_profile", "details": {}, "receipt": {}}
	var paths: Array[String] = []
	var cursor: Variant = profile_id
	while cursor != null:
		for path: String in profiles[cursor]["font_files"]:
			paths.append(path)
		cursor = profiles[cursor]["fallback_profile"]
	return {"ok": true, "code": &"ok", "value": paths, "receipt": {}}
