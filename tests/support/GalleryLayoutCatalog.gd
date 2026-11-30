extends "res://scripts/ui/gallery/GalleryRecordCatalog.gd"

var _defaults: Dictionary
var _versions := {}

func _init(defaults: Dictionary, versions: Array) -> void:
	_defaults = defaults
	for version: Dictionary in versions:
		var identity: String = SIGNATURE.signature_id(version.signature).value
		_versions[identity] = version

func projection(record_id: String, signature_id: String, locale: String) -> Dictionary:
	var details: Dictionary = _defaults.get(record_id, {})
	var version := _version(record_id, signature_id)
	return {"sentence": _text(version.get("sentence", details.get("sentence", [])), locale),
		"media_asset_id": version.get("media_asset_id", details.get("media_asset_id", ""))}

func version_cue(record_id: String, signature_id: String, locale: String) -> String:
	return _text(_version(record_id, signature_id).get("version_cue", []), locale)

func _version(record_id: String, signature_id: String) -> Dictionary:
	var version: Dictionary = _versions.get(signature_id, {})
	if version.is_empty(): return {}
	var entry: Dictionary = SIGNATURE.entry_record_view(version.signature.entry_id).value
	if SIGNATURE.semantic_ending_id(str(entry.ending_id if entry.ending_id != null else version.signature.entry_id)) != record_id: return {}
	return version

func _text(values: Array, locale: String) -> String:
	if values.is_empty(): return ""
	var language := locale.replace("_", "-")
	return values[2 if language == "zh-HK" else (1 if language.begins_with("zh") else 0)]
