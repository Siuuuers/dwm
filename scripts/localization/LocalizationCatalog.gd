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
		var version: Variant = catalog.get("schema_version")
		if version == 3 or version == 4:
			var source: Dictionary = catalogs.get(catalog.get("keys_from"), {})
			var messages: Variant = _expand_messages(source, catalog)
			if catalog.get("locale") != record.id or messages == null:
				return {"ok": false, "code": &"invalid_locale_file", "message": record.ui_file}
			catalog = {"locale": catalog.locale, "schema_version": 2.0, "messages": messages}
		catalogs[record["id"]] = catalog
	return {"ok": true, "value": {"manifest": manifest, "catalogs": catalogs}}

static func _expand_messages(source: Dictionary, catalog: Dictionary) -> Variant:
	var texts: Variant = catalog.get("messages")
	if not source.get("messages") is Dictionary or not texts is Array: return null
	var keys: Array = source.messages.keys()
	if texts.size() != keys.size(): return null
	var messages := {}
	if catalog.schema_version == 3:
		for index in keys.size():
			messages[keys[index]] = texts[index]
		return messages
	var indices: Variant = catalog.get("key_indices")
	if not indices is Array or indices.size() != keys.size(): return null
	for index in keys.size():
		var position: Variant = indices[index]
		if not position is float or position < 0 or position >= keys.size() or position != floorf(position):
			return null
		messages[keys[int(position)]] = texts[index]
	return messages if messages.size() == keys.size() else null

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
