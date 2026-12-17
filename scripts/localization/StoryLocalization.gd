extends RefCounted

const STORY_FILE := preload("res://scripts/data/StoryFile.gd")
const LOCALES := ["en", "zh_HK", "zh_CN", "ja", "ko"]
const _STRIKE_MARK := "\u0336"
static var _catalogs: Dictionary = {}

static func catalog(locale: String) -> Dictionary:
	var cached: Variant = _catalogs.get(locale)
	if cached != null: return cached
	if locale not in LOCALES: return {}
	var source := STORY_FILE.read_text("res://localization/story/%s.json" % locale)
	var parsed: Variant = JSON.parse_string(source) if not source.is_empty() else {}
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
	if secondary.is_empty() or secondary == "en":
		var translated := _translation(primary, line_id, source)
		if translated.is_empty():
			return {"text": source, "content_locale": "en", "secondary_text": "", "secondary_locale": ""}
		return {"text": translated, "content_locale": primary,
			"secondary_text": source if secondary == "en" else "", "secondary_locale": secondary}
	var result := {}
	_write_pair(result, primary, secondary, line_id, source, catalog("en"))
	return result

static func _write_pair(result: Dictionary, primary: String, secondary: String, line_id: String, source: String, english: Dictionary) -> void:
	result["text"] = source
	result["content_locale"] = "en"
	result["secondary_text"] = ""
	result["secondary_locale"] = ""
	if english.get(line_id) != source: return
	if primary != "en":
		var translated: Variant = catalog(primary).get(line_id)
		if translated is String and translated != "":
			result.text = translated
			result.content_locale = primary
	if secondary.is_empty() or secondary == result.content_locale: return
	var value: Variant = source if secondary == "en" else catalog(secondary).get(line_id)
	if secondary == "en" or (value is String and value != ""):
		result.secondary_text = value
		result.secondary_locale = secondary

static func localize_caption_rows(result: Dictionary, locale: String, secondary: String = "") -> Dictionary:
	if not result.get("ok", false) or result.value.captions.is_empty(): return result
	var english := {} if locale == "en" and (secondary.is_empty() or secondary == "en") else catalog("en")
	var primary_lines: Dictionary
	var secondary_lines: Dictionary
	var catalogs_ready := false
	for row: Dictionary in result.value.captions:
		var line_id := str(row.get("line_id", ""))
		var source := str(row.text)
		row.text = source
		row["content_locale"] = "en"
		row["secondary_text"] = ""
		row["secondary_locale"] = ""
		if english.get(line_id) != source: continue
		if not catalogs_ready:
			primary_lines = english if locale == "en" else catalog(locale)
			secondary_lines = english if secondary.is_empty() or secondary == "en" else catalog(secondary)
			catalogs_ready = true
		if locale != "en":
			var translated: Variant = primary_lines.get(line_id)
			if translated is String and translated != "":
				row.text = translated
				row.content_locale = locale
		if secondary.is_empty() or secondary == row.content_locale: continue
		var value: Variant = source if secondary == "en" else secondary_lines.get(line_id)
		if secondary == "en" or (value is String and value != ""):
			row.secondary_text = value
			row.secondary_locale = secondary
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
