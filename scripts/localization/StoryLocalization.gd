extends RefCounted

const LOCALES := ["en", "zh_HK", "zh_CN", "ja", "ko"]
const _STRIKE_MARK := "\u0336"
static var _catalogs: Dictionary = {}

static func catalog(locale: String) -> Dictionary:
	if locale not in LOCALES: return {}
	if not _catalogs.has(locale):
		var path := "res://localization/story/%s.json" % locale
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
		_catalogs[locale] = parsed if parsed is Dictionary else {}
	return _catalogs[locale]

static func _translation(locale: String, line_id: String, source: String) -> String:
	if locale == "en" or catalog("en").get(line_id) != source: return ""
	var value: Variant = catalog(locale).get(line_id)
	return value if value is String else ""

static func has_translation(locale: String, line_id: String, source: String) -> bool:
	return not _translation(locale, line_id, source).is_empty()

static func text(locale: String, line_id: String, source: String) -> String:
	var value := _translation(locale, line_id, source)
	return source if value.is_empty() else value

static func resolve(locale: String, line_id: String, source: String) -> Dictionary:
	var value := _translation(locale, line_id, source)
	if value.is_empty(): return {"text": source, "content_locale": "en"}
	return {"text": value, "content_locale": locale}

static func pair(primary: String, secondary: String, line_id: String, source: String) -> Dictionary:
	var result := {}
	_write_pair(result, primary, secondary, line_id, source)
	return result

static func _write_pair(result: Dictionary, primary: String, secondary: String, line_id: String, source: String) -> void:
	var translated := _translation(primary, line_id, source)
	result["text"] = source if translated.is_empty() else translated
	result["content_locale"] = "en" if translated.is_empty() else primary
	result["secondary_text"] = ""
	result["secondary_locale"] = ""
	if secondary.is_empty() or secondary == result.content_locale: return
	var value := source if secondary == "en" else _translation(secondary, line_id, source)
	if secondary == "en" or not value.is_empty():
		result.secondary_text = value
		result.secondary_locale = secondary

static func localize_caption_rows(result: Dictionary, locale: String, secondary: String = "") -> Dictionary:
	if not result.get("ok", false): return result
	for row: Dictionary in result.value.captions:
		_write_pair(row, locale, secondary, str(row.get("line_id", "")), str(row.text))
	return result

static func display_markup(source: String) -> String:
	if not source.contains(_STRIKE_MARK):
		return source.replace("[", "[lb]")
	var rendered := ""
	var striking := false
	for index in source.length():
		var character := source[index]
		var marked := character == _STRIKE_MARK or (index + 1 < source.length() and source[index + 1] == _STRIKE_MARK)
		if marked != striking:
			rendered += "[s]" if marked else "[/s]"
			striking = marked
		rendered += "[lb]" if character == "[" else character
	if striking: rendered += "[/s]"
	return rendered
