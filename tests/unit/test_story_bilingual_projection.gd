extends "res://addons/gut/test.gd"
## Synthetic writing-system samples exercise presentation, not approved story prose.
const STORY := preload("res://scripts/localization/StoryLocalization.gd")
var _saved_catalogs: Dictionary

func before_each() -> void:
	_saved_catalogs = STORY._catalogs
	STORY._catalogs = {
		"en": {"line.sample.a": "A sample.", "line.sample.b": "A sample.",
			"line.sample.thought": "A thought.", "choice.sample.left": "Choose left."},
		"zh_HK": {"line.sample.a": "範例甲。", "line.sample.b": "範例乙。"},
		"zh_CN": {"line.sample.a": "示例。"},
		"ja": {"line.sample.a": "例です。", "line.sample.thought": "考え。"},
		"ko": {"line.sample.a": "예시입니다.", "choice.sample.left": "왼쪽 선택."}}

func after_each() -> void:
	STORY._catalogs = _saved_catalogs

func test_every_registered_locale_pairs_and_swaps_without_changing_identity() -> void:
	for locale: String in STORY.LOCALES:
		var paired := STORY.pair("en", locale, "line.sample.a", "A sample.")
		assert_eq(paired.text, "A sample.")
		assert_eq(paired.content_locale, "en")
		assert_eq(paired.secondary_text, "" if locale == "en" else STORY.catalog(locale)["line.sample.a"])
		var swapped := STORY.pair(locale, "en", "line.sample.a", "A sample.")
		assert_eq(swapped.text, STORY.catalog(locale)["line.sample.a"])
		assert_eq(swapped.content_locale, locale)
		assert_eq(swapped.secondary_text, "" if locale == "en" else "A sample.")

func test_missing_secondary_and_source_fallback_have_no_duplicate_row() -> void:
	assert_eq(STORY.pair("ja", "ko", "line.sample.thought", "A thought."), {
		"text": "考え。", "content_locale": "ja", "secondary_text": "", "secondary_locale": ""})
	assert_eq(STORY.pair("ko", "en", "line.sample.thought", "A thought."), {
		"text": "A thought.", "content_locale": "en", "secondary_text": "", "secondary_locale": ""})
	assert_eq(STORY.pair("ko", "ja", "line.sample.thought", "A thought."), {
		"text": "A thought.", "content_locale": "en", "secondary_text": "考え。", "secondary_locale": "ja"})
	assert_eq(STORY.pair("ja", "", "line.sample.a", "A sample.").secondary_text, "")

func test_source_edits_do_not_select_stale_variant_translation() -> void:
	var projected := STORY.pair("ja", "zh_HK", "line.sample.a", "Edited draft.")
	assert_eq(projected.text, "Edited draft.")
	assert_eq(projected.content_locale, "en")
	assert_eq(projected.secondary_text, "")
	assert_eq(STORY.pair("en", "zh_HK", "line.sample.a", "A sample.").secondary_text, "範例甲。")
	assert_eq(STORY.pair("en", "zh_HK", "line.sample.b", "A sample.").secondary_text, "範例乙。")

func test_history_localizes_projected_rows_and_preserves_publication_identity() -> void:
	var source := {"ok": true, "value": {"captions": [
		{"line_id": "line.sample.a", "text": "A sample.", "publication_id": "publication-a"},
		{"line_id": "line.sample.b", "text": "A sample.", "publication_id": "publication-b"}]}}
	var projected := STORY.localize_caption_rows(source, "zh_HK", "ja")
	assert_eq(projected.value.captions.size(), 2)
	assert_eq(projected.value.captions[0].text, "範例甲。")
	assert_eq(projected.value.captions[0].secondary_text, "例です。")
	assert_eq(projected.value.captions[1].text, "範例乙。")
	assert_eq(projected.value.captions[1].secondary_text, "")
	assert_eq(projected.value.captions[1].publication_id, "publication-b")
	assert_eq(projected.value.captions[0].publication_id, "publication-a")

func test_history_checks_each_source_before_showing_either_translation() -> void:
	var rows := [
		{"line_id": "line.sample.a", "text": "A sample."},
		{"line_id": "line.sample.a", "text": "Edited.", "secondary_text": "Stale", "secondary_locale": "ko"},
		{"line_id": "line.sample.thought", "text": "A thought."}]
	STORY.localize_caption_rows({"ok": true, "value": {"captions": rows}}, "ko", "ja")
	assert_eq(rows[0].text, "예시입니다.")
	assert_eq(rows[0].secondary_text, "例です。")
	assert_eq(rows[1], {"line_id": "line.sample.a", "text": "Edited.", "content_locale": "en",
		"secondary_text": "", "secondary_locale": ""})
	assert_eq(rows[2].content_locale, "en")
	assert_eq(rows[2].secondary_text, "考え。")

func test_history_batch_matches_individual_captions_for_all_language_pairs() -> void:
	for primary: String in STORY.LOCALES:
		for secondary: String in STORY.LOCALES + ["", "unsupported"]:
			var rows := [
				{"line_id": "line.sample.a", "text": "Edited."},
				{"line_id": "line.sample.b", "text": "A sample."},
				{"line_id": "line.sample.thought", "text": "A thought."},
				{"line_id": "line.sample.a", "text": "A sample."}]
			var expected := rows.duplicate(true)
			for row: Dictionary in expected:
				row.merge(STORY.pair(primary, secondary, row.line_id, row.text), true)
			STORY.localize_caption_rows({"ok": true, "value": {"captions": rows}}, primary, secondary)
			assert_eq(rows, expected, primary + "/" + secondary)

func test_history_normalizes_text_and_clears_stale_languages_in_place() -> void:
	var row := {"line_id": &"line.sample.a", "text": &"A sample.", "publication_id": "first"}
	var result := {"ok": true, "value": {"captions": [row]}}
	assert_true(is_same(STORY.localize_caption_rows(result, "ja", "en"), result))
	assert_eq(row.text, "例です。")
	assert_eq(row.secondary_text, "A sample.")
	row.text = 123
	STORY.localize_caption_rows(result, "en")
	assert_eq(row.text, "123")
	assert_eq(row.content_locale, "en")
	assert_eq(row.secondary_text, "")
	assert_eq(row.secondary_locale, "")
	assert_eq(row.publication_id, "first")

func test_choices_use_the_same_projection_and_actual_content_locale() -> void:
	assert_eq(STORY.pair("ko", "en", "choice.sample.left", "Choose left."), {
		"text": "왼쪽 선택.", "content_locale": "ko", "secondary_text": "Choose left.", "secondary_locale": "en"})
	assert_eq(STORY.resolve("zh_CN", "choice.sample.left", "Choose left."), {
		"text": "Choose left.", "content_locale": "en"})

func test_shipped_catalogues_preserve_values_and_cached_identity() -> void:
	STORY._catalogs = {}
	for locale: String in STORY.LOCALES:
		var expected := preload("res://scripts/validation/StrictJson.gd").parse_object(
			FileAccess.get_file_as_string("res://localization/story/%s.json" % locale))
		assert_true(expected.ok)
		var actual := STORY.catalog(locale)
		assert_false(actual.is_empty())
		assert_eq(actual, expected.value)
		assert_true(is_same(actual, STORY.catalog(locale)))
	assert_eq(STORY.catalog("unsupported"), {})

func test_display_markup_keeps_brackets_literal_with_and_without_strikethrough() -> void:
	assert_eq(STORY.display_markup("Read [b]aloud[/b]."), "Read [lb]b]aloud[lb]/b].")
	assert_eq(STORY.display_markup("A\u0336[\u0336B"), "[s]A\u0336[lb]\u0336[/s]B")
