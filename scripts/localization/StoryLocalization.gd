extends RefCounted

const STORY_FILE := preload("res://scripts/data/StoryFile.gd")
const LOCALES := ["en", "zh_HK", "zh_CN", "ja", "ko"]
const _STRIKE_MARK := "\u0336"
static var _catalogs: Dictionary = {}
static var _packed_line_ids: Array = []

static func catalog(locale: String) -> Dictionary:
	var cached: Variant = _catalogs.get(locale)
	if cached != null: return cached
	if locale not in LOCALES: return {}
	var source := STORY_FILE.read_text("res://localization/story/%s.json" % locale)
	if locale != "en" and source.begins_with("lines-v1\n"):
		if _packed_line_ids.is_empty(): catalog("en")
		var values := source.split("\n")
		if values.size() != _packed_line_ids.size() + 1: return {}
		var translated := {}
		for index in _packed_line_ids.size():
			translated[_packed_line_ids[index]] = values[index + 1]
		_catalogs[locale] = translated
		return translated
	var parsed: Variant = JSON.parse_string(source) if not source.is_empty() else {}
	if locale == "en" and parsed is Dictionary and parsed.has("passages"):
		var registration := DialogicEntryManifest.scene_registration()
		if not registration.ok or not parsed.passages is Array or not parsed.get("choices") is Dictionary: return {}
		var entries: Array = registration.value.caption_registry.entries
		var english := {}
		for index in parsed.passages:
			if not index is float or index < 0 or index >= entries.size() or index != int(index): return {}
			for line: Dictionary in entries[int(index)].lines:
				english[line.line_id] = line.text
		english.merge(parsed.choices)
		_packed_line_ids = english.keys()
		parsed = english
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
	var primary_text: Variant = null
	var secondary_text: Variant = null
	if catalog("en").get(line_id) == source:
		if primary != "en": primary_text = catalog(primary).get(line_id)
		if secondary != primary: secondary_text = catalog(secondary).get(line_id)
	var has_primary: bool = primary_text is String and primary_text != ""
	var has_secondary: bool = secondary_text is String and secondary_text != ""
	return {"text": primary_text if has_primary else source, "content_locale": primary if has_primary else "en",
		"secondary_text": secondary_text if has_secondary else "", "secondary_locale": secondary if has_secondary else ""}

static func localize_caption_rows(result: Dictionary, locale: String, secondary: String = "") -> Dictionary:
	if not result.get("ok", false) or result.value.captions.is_empty(): return result
	var english := {} if locale == "en" and (secondary.is_empty() or secondary == "en") else catalog("en")
	var primary_lines: Dictionary
	var secondary_lines: Dictionary
	var catalogs_ready := false
	for row: Dictionary in result.value.captions:
		var source: Variant = row.text
		if not source is String:
			source = str(source)
			row.text = source
		row["content_locale"] = "en"
		row["secondary_text"] = ""
		row["secondary_locale"] = ""
		if english.is_empty(): continue
		var line_id: Variant = row.get("line_id", "")
		if not line_id is String: line_id = str(line_id)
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
