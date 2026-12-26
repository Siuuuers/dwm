extends "res://addons/gut/test.gd"

const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
const DESKTOP := preload("res://scripts/ui/desktop/DesktopTheme.gd")
const MINES := preload("res://scripts/ui/minesweeper/MinesweeperTheme.gd")
const SHOP := preload("res://scripts/ui/shop/ShopTheme.gd")
const SETTINGS := preload("res://scripts/ui/SettingsTheme.gd")
const PAUSE := preload("res://scripts/ui/pause/PauseTheme.gd")
const GALLERY := preload("res://scripts/ui/gallery/GalleryTheme.gd")
const CAPTION := preload("res://scripts/ui/witnessed/WitnessedCaptionTheme.gd")
const BACKUP := preload("res://scripts/ui/backup/BackupTheme.gd")
const GALLERY_ROW := preload("res://scripts/ui/gallery/GalleryRecordButton.gd")
const GALLERY_PAPER := preload("res://scripts/ui/gallery/GalleryRecordPaper.gd")
const LOCALES := ["en", "zh_CN", "zh_HK", "ja", "ko"]
const STYLES := ["pixel", "readable"]
const PERCENTS := [100, 125, 150]
const READABLE_NAMES := {"en": "source sans", "zh_CN": "source han sans sc",
	"zh_HK": "source han sans hc", "ja": "source han sans", "ko": "source han sans k"}

func test_explicit_style_resolves_locale_correct_faces_and_size_contracts() -> void:
	var pixel_paths := {}
	var readable_paths := {}
	for locale: String in LOCALES:
		for percent: int in PERCENTS:
			for style: String in STYLES:
				var font: Font = TYPOGRAPHY.font(locale, percent, style)
				assert_true(font is FontFile, "%s/%s/%d uses a registered face" % [locale, style, percent])
				if not font is FontFile: continue
				var base := 24 if style == "pixel" else 20
				assert_eq(TYPOGRAPHY.font_size(locale, percent, 20, style), int(base * percent / 100.0))
				assert_eq(TYPOGRAPHY.font_size(locale, percent, 24, style), int(24 * percent / 100.0))
				assert_true(font.fallbacks.is_empty(), "Primary faces do not acquire another theme's fallback list")
				if style == "pixel":
					pixel_paths[font.resource_path] = true
					assert_string_contains(font.get_font_name().to_lower(), "fusion pixel")
					assert_false(font.allow_system_fallback)
					assert_eq(font.antialiasing, TextServer.FONT_ANTIALIASING_NONE)
					assert_eq(font.subpixel_positioning, TextServer.SUBPIXEL_POSITIONING_DISABLED)
					assert_eq(font.hinting, TextServer.HINTING_NONE)
				else:
					readable_paths[font.resource_path] = true
					if locale in ["ja", "ko"]:
						assert_eq(font.get_font_name().to_lower(), READABLE_NAMES[locale])
						assert_false(font.allow_system_fallback)
					else:
						assert_string_contains(font.get_font_name().to_lower(), READABLE_NAMES[locale])
					assert_ne(font.antialiasing, TextServer.FONT_ANTIALIASING_NONE)
	assert_eq(pixel_paths.size(), 15, "Each locale/percentage selects its native pixel master")
	assert_eq(readable_paths.size(), 5, "Readable faces scale without substituting another region")

func test_readable_collection_preserves_regional_glyphs_in_theme_and_story_fonts() -> void:
	var server := TextServerManager.get_primary_interface()
	for locale: String in ["zh_CN", "zh_HK"]:
		var region := "sc" if locale == "zh_CN" else "hc"
		var primary := TYPOGRAPHY.font(locale, 100, "readable")
		var source_dir := primary.resource_path.get_base_dir()
		var original := load(source_dir.path_join("source-han-sans-%s-regular.otf" % region)) as FontFile
		var expected := original.get_rids()[0]
		var theme_font := TYPOGRAPHY.multilingual_font(locale, 100, "readable")
		var story := TYPOGRAPHY.story_font(locale, 100, "readable")
		for face: Font in [primary, theme_font, story]:
			assert_eq(face.get_font_name(), original.get_font_name())
			for character in "骨直令":
				var code := String(character).unicode_at(0)
				assert_eq(server.font_get_glyph_index(face.get_rids()[0], 24, code, 0),
					server.font_get_glyph_index(expected, 24, code, 0))

func test_japanese_and_korean_collection_faces_match_regional_outlines() -> void:
	var server := TextServerManager.get_primary_interface()
	for locale: String in ["ja", "ko"]:
		var region := "jp" if locale == "ja" else "kr"
		var primary := TYPOGRAPHY.font(locale, 100, "readable")
		var path := primary.resource_path.get_base_dir().path_join("source-han-sans-%s-regular.otf" % region)
		var original := load(path) as FontFile
		var expected := original.get_rids()[0]
		var theme_font := TYPOGRAPHY.multilingual_font(locale, 100, "readable")
		var story := TYPOGRAPHY.story_font(locale, 100, "readable")
		var sample := "骨直令かな" if locale == "ja" else "骨直令한글"
		for face: Font in [primary, theme_font, story]:
			var actual := face.get_rids()[0]
			assert_eq(server.font_get_face_index(actual), 0 if locale == "ja" else 1)
			for character in sample:
				var code := String(character).unicode_at(0)
				var source := server.font_get_glyph_index(expected, 24, code, 0)
				var glyph := server.font_get_glyph_index(actual, 24, code, 0)
				var outline := server.font_get_glyph_contours(expected, 24, source)
				assert_gt(source, 0)
				assert_false(outline.is_empty())
				assert_eq(server.font_get_glyph_contours(actual, 24, glyph), outline)
				assert_eq(server.font_get_glyph_advance(actual, 24, glyph),
					server.font_get_glyph_advance(expected, 24, source))

func test_registered_faces_own_every_catalog_and_english_fallback_glyph() -> void:
	var english := _catalog_characters("en")
	for locale: String in LOCALES:
		var characters := english.duplicate()
		characters.merge(_catalog_characters(locale))
		for style: String in STYLES:
			for percent: int in PERCENTS:
				var font: Font = TYPOGRAPHY.font(locale, percent, style)
				var missing: Array[int] = []
				for code: int in characters:
					if not font.has_char(code): missing.append(code)
				assert_eq(missing, [], "%s/%s/%d owns catalog glyphs without system fallback" % [locale, style, percent])

func test_every_theme_uses_requested_style_and_all_caption_font_slots() -> void:
	for locale: String in LOCALES:
		for percent: int in PERCENTS:
			for style: String in STYLES:
				var font: Font = TYPOGRAPHY.font(locale, percent, style)
				var themes := [DESKTOP.build(locale, percent, &"after_hours", false, "standard", style),
					MINES.build(locale, percent, &"after_hours", false, "standard", style),
					SHOP.build(locale, percent, &"after_hours", 1, false, "standard", style),
					SETTINGS.build(locale, percent, &"after_hours", false, "standard", 1, style),
					PAUSE.build(locale, percent, "AfterHours", false, "standard", style),
					GALLERY.build(locale, percent, &"after_hours", style),
					CAPTION.build(locale, percent, "AfterHours", false, "standard", false, 1, true, style),
					BACKUP.build(locale, percent, &"after_hours", 1, false, "standard", style)]
				for index: int in themes.size():
					var theme: Theme = themes[index]
					assert_not_null(theme)
					if theme == null: continue
					var actual: Font = theme.default_font.base_font if theme.default_font is FontVariation else theme.default_font
					assert_same(actual, font, "Theme %d honors %s/%s/%d" % [index, locale, style, percent])
					var base := 20 if index in [1, 2, 6] else 24
					var expected_size := TYPOGRAPHY.gallery_font_size(percent) if index == 5 else TYPOGRAPHY.font_size(locale, percent, base, style)
					assert_eq(theme.default_font_size, expected_size)
				var caption: Theme = themes[6]
				for slot: StringName in [&"normal_font", &"bold_font", &"italics_font", &"bold_italics_font", &"mono_font"]:
					assert_same(caption.get_font(slot, &"RichTextLabel"), TYPOGRAPHY.story_font(locale, percent, style))

func test_multilingual_fallbacks_preserve_order_for_locale_aliases() -> void:
	for style: String in STYLES:
		for percent: int in PERCENTS:
			var faces: Array[Font] = []
			for locale: String in LOCALES:
				faces.append(TYPOGRAPHY.font(locale, percent, style))
			for index: int in LOCALES.size():
				var alias := " " + String(LOCALES[index]).replace("_", "-").to_upper() + " "
				var variation := TYPOGRAPHY.multilingual_font(alias, percent, style)
				var expected := faces.duplicate()
				expected.remove_at(index)
				var other := TYPOGRAPHY.multilingual_font(LOCALES[index], percent, style)
				other.fallbacks = []
				assert_same(variation.base_font, faces[index])
				assert_eq(variation.fallbacks, expected)
				var story := TYPOGRAPHY.story_font(LOCALES[index], percent, style)
				assert_same(TYPOGRAPHY.story_font(alias, percent, style), story)
				var standard := TYPOGRAPHY.story_font(LOCALES[index], 100, style)
				if faces[index] == TYPOGRAPHY.font(LOCALES[index], 100, style):
					assert_same(story, standard)
				else:
					assert_not_same(story, standard)

func test_chinese_locale_spellings_share_faces_without_adding_fallbacks() -> void:
	for style: String in STYLES:
		for percent: int in PERCENTS:
			for region: String in ["CN", "HK"]:
				var face := TYPOGRAPHY.font("zh_" + region, percent, style)
				assert_not_null(face)
				for locale: String in ["zh-" + region, " Zh_" + region.to_lower() + " "]:
					assert_same(TYPOGRAPHY.font(locale, percent, style), face)
					assert_eq(TYPOGRAPHY.font_size(locale, percent, 20, style),
						TYPOGRAPHY.font_size("zh_" + region, percent, 20, style))
				assert_null(TYPOGRAPHY.font("zh_" + region, 110, style))
			assert_null(TYPOGRAPHY.font("zh_TW", percent, style))
			assert_eq(TYPOGRAPHY.multilingual_font("en", percent, style).fallbacks.size(), 4)

func test_interleaved_styles_do_not_change_another_fixture_or_shared_fallbacks() -> void:
	var pixel := SETTINGS.build("en", 150)
	var readable := SETTINGS.build("ja", 100, &"after_hours", false, "standard", 1, "readable")
	var pixel_font: Font = pixel.default_font.base_font
	var readable_font: Font = readable.default_font.base_font
	var original_pixel_fallbacks := pixel.default_font.fallbacks.duplicate()
	var original_readable_fallbacks := readable.default_font.fallbacks.duplicate()
	for locale: String in LOCALES:
		for style: String in STYLES:
			var other := SETTINGS.build(locale, 125, &"midnight", false, "standard", 1, style)
			other.default_font.fallbacks = []
	assert_same(pixel.default_font.base_font, pixel_font)
	assert_same(readable.default_font.base_font, readable_font)
	assert_eq(pixel.default_font.fallbacks, original_pixel_fallbacks)
	assert_eq(readable.default_font.fallbacks, original_readable_fallbacks)
	assert_same(TYPOGRAPHY.font("en", 150), pixel_font, "Default remains Pixel after interleaved Readable requests")
	assert_same(TYPOGRAPHY.font("ja", 100, "readable"), readable_font)
	assert_true(pixel_font.fallbacks.is_empty())
	assert_true(readable_font.fallbacks.is_empty())

func test_readable_gallery_rows_and_record_paper_measure_real_font_height() -> void:
	var samples := {"en": "A remembered afternoon with familiar voices.", "zh_CN": "与熟悉的声音一起，记住这个下午。",
		"zh_HK": "與熟悉的聲音一起，記住這個下午。", "ja": "なじみのある声とともに、この午後を覚えている。", "ko": "익숙한 목소리와 함께 이 오후를 기억합니다."}
	for locale: String in LOCALES:
		for percent: int in PERCENTS:
			var theme := GALLERY.build(locale, percent, &"after_hours", "readable")
			var row := GALLERY_ROW.new()
			row.theme = theme
			row.text = samples[locale]
			row.language = locale.replace("_", "-")
			add_child_autofree(row)
			var paper := GALLERY_PAPER.new()
			paper.theme = theme
			add_child_autofree(paper)
			paper.set_copy(samples[locale], samples[locale].repeat(5), locale, true)
			await get_tree().process_frame
			row.refresh_caption()
			paper.refresh_layout(true)
			assert_gte(row.caption.size.y, row.caption.get_minimum_size().y)
			assert_lte(row.caption.position.y + row.caption.size.y, row.custom_minimum_size.y)
			for label: Label in [paper.title_label, paper.sentence_label]:
				assert_gte(label.size.y, label.get_minimum_size().y, "Actual ascender/descent fits %s/%d" % [locale, percent])
				assert_false(label.clip_text)
			assert_lte(paper.title_label.position.y + paper.title_label.size.y, paper.sentence_label.position.y)
			assert_gte(paper.content_extent, paper.sentence_label.position.y + paper.sentence_label.size.y)

func test_story_fallbacks_preserve_shared_primary_faces() -> void:
	for locale: String in LOCALES:
		for percent: int in PERCENTS:
			for style: String in STYLES:
				var primary := TYPOGRAPHY.font(locale, percent, style) as FontFile
				var size := TYPOGRAPHY.gallery_font_size(percent)
				var metrics := Vector2(primary.get_ascent(size), primary.get_descent(size))
				var story := TYPOGRAPHY.story_font(locale, percent, style)
				assert_not_same(story, primary)
				if style == "pixel" or locale in ["ja", "ko"]:
					assert_true(story is FontVariation)
					assert_same(story.base_font, primary)
					assert_false(primary.allow_system_fallback)
					assert_eq(story.variation_face_index, primary.get_face_index(0))
					assert_eq(story.get_rids()[0], primary.get_rids()[0])
				else:
					assert_true(story.data == primary.data)
					assert_eq(story.get_face_index(0), primary.get_face_index(0))
					for property: StringName in [&"antialiasing", &"generate_mipmaps", &"disable_embedded_bitmaps",
							&"multichannel_signed_distance_field", &"msdf_pixel_range", &"msdf_size",
							&"force_autohinter", &"modulate_color_glyphs", &"hinting", &"subpixel_positioning",
							&"keep_rounding_remainders", &"oversampling", &"fixed_size", &"fixed_size_scale_mode",
							&"opentype_feature_overrides", &"font_name", &"style_name", &"font_style", &"font_weight", &"font_stretch"]:
						assert_eq(story.get(property), primary.get(property), "%s %s" % [locale, property])
					assert_false(story.allow_system_fallback)
				if style == "readable" and locale in ["ja", "ko"]:
					assert_eq(story.fallbacks, [load("res://assets/ui/contacts/fonts/dejavu-sans-fallback.ttf"),
						TYPOGRAPHY.font("zh_HK", percent, "readable")])
				var previous := primary.duplicate() as FontFile
				previous.clear_cache()
				previous.set_face_index(0, primary.get_face_index(0))
				previous.fallbacks = story.fallbacks
				previous.allow_system_fallback = false
				var text := "Sylvia — café… 繁體 简体 日本語 한국어 ♡"
				assert_eq(story.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size),
					previous.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size))
				assert_eq(story.get_ascent(size), previous.get_ascent(size))
				assert_eq(story.get_descent(size), previous.get_descent(size))
				assert_true(story.has_char(0x0219))
				assert_true(primary.fallbacks.is_empty())
				assert_eq(Vector2(primary.get_ascent(size), primary.get_descent(size)), metrics)
				assert_same(TYPOGRAPHY.story_font(locale, percent, style), story)

func test_invalid_font_tuple_is_refused_without_changing_default_selection() -> void:
	var before: Font = TYPOGRAPHY.font("en", 100)
	var readable := TYPOGRAPHY.story_font("en", 100, "readable")
	assert_not_null(readable)
	assert_null(TYPOGRAPHY.story_font("en", 110, "readable"))
	assert_same(TYPOGRAPHY.story_font("en", 150, "readable"), readable)
	assert_null(TYPOGRAPHY.story_font("en", 100, "unknown"))
	assert_null(TYPOGRAPHY.story_font("en", 110))
	assert_null(TYPOGRAPHY.story_font("unknown", 100, "readable"))
	assert_null(TYPOGRAPHY.font("en", 100, "unknown"))
	assert_null(TYPOGRAPHY.font("en", 110, "pixel"))
	assert_null(TYPOGRAPHY.font("unknown", 100, "readable"))
	assert_eq(TYPOGRAPHY.font_size("en", 100, 20, "unknown"), 0)
	assert_null(DESKTOP.build("en", 100, &"after_hours", false, "standard", "unknown"))
	assert_same(TYPOGRAPHY.font("en", 100), before)

func _catalog_characters(locale: String) -> Dictionary:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://localization/ui/%s.json" % locale))
	var characters := {}
	for row: Dictionary in catalog.messages:
		for character: String in str(row.text):
			if not character.strip_edges().is_empty(): characters[character.unicode_at(0)] = true
	return characters

func test_english_shop_glyph_check_matches_font_and_symbol_policy() -> void:
	var primary := TYPOGRAPHY.font("en", 100)
	assert_true(SHOP._covers_english_catalog(primary, []))
	var rows := [{"name": "Bookend", "description": "Available. ".repeat(64)}, {"blank": true}]
	for codepoint: int in range(1, 256) + [0x2212, 0x2013, 0x0301, 0x4E66, 0x1F680]:
		rows[0].name = "Bookend" + String.chr(codepoint)
		var allowed: bool = codepoint < 128 or codepoint in [0x2212, 0x00D7]
		assert_eq(SHOP._covers_english_catalog(primary, rows), allowed and primary.has_char(codepoint), "U+%04X" % codepoint)
	rows[0].name = "Bookend"
	rows[0].description += "書"
	assert_false(SHOP._covers_english_catalog(primary, rows))
	rows[0].description = "−2 × 3"
	assert_true(SHOP._covers_english_catalog(primary, rows))

func test_pixel_collection_preserves_each_original_face_in_every_role() -> void:
	var server := TextServerManager.get_primary_interface()
	for percent: int in PERCENTS:
		for locale: String in LOCALES:
			var primary := TYPOGRAPHY.font(locale, percent) as FontFile
			var base := primary.resource_path.get_basename()
			var path := base + (".res" if ResourceLoader.exists(base + ".res") else ".otf.woff2")
			var original := load(path) as FontFile
			var size := TYPOGRAPHY.font_size(locale, percent)
			assert_eq(primary.get_height(size), original.get_height(size))
			var fonts := [primary, TYPOGRAPHY.multilingual_font(locale, percent, "pixel"),
				TYPOGRAPHY.story_font(locale, percent), SHOP._catalog_font(locale, percent, "pixel", [])]
			for font: Font in fonts:
				assert_eq(font.get_font_name(), original.get_font_name())
				var rid := font.get_rids()[0]
				assert_eq(server.font_get_face_index(rid), primary.get_face_index(0))
				for character in "Wi骨直令漢字かな한글":
					var code := String(character).unicode_at(0)
					assert_eq(server.font_get_glyph_index(rid, size, code, 0),
						server.font_get_glyph_index(original.get_rids()[0], size, code, 0))

func test_registered_shop_font_covers_fixed_english_labels_and_price_symbols() -> void:
	var primary := TYPOGRAPHY.font("en", 100)
	assert_null(SHOP._outside_printable.search(SHOP._english_labels))
	for character: String in SHOP._english_labels:
		assert_true(primary.has_char(character.unicode_at(0)), character)


func test_shop_printable_ascii_shortcut_only_applies_to_registered_english_pixel_font() -> void:
	var primary := TYPOGRAPHY.font("en", 100)
	for codepoint: int in range(32, 127):
		assert_true(primary.has_char(codepoint), String.chr(codepoint))
	var partial := FontFile.new()
	partial.fixed_size = 8
	partial.allow_system_fallback = false
	for codepoint: int in range(32, 126) + [0x2212, 0x00D7]:
		partial.set_glyph_advance(0, 8, codepoint, Vector2(8, 8))
	var rows := [{"name": "Bookend"}]
	assert_true(SHOP._covers_english_catalog(partial, rows))
	rows[0].name += "~"
	assert_false(SHOP._covers_english_catalog(partial, rows))
	assert_true(SHOP._covers_english_catalog(primary, rows))

func test_completed_settings_and_confirmation_themes_publish_style_changes() -> void:
	var settings := SETTINGS.build("en", 100)
	var confirmation := SETTINGS.confirmation_theme(settings, 24, false)
	for theme: Theme in [settings, confirmation]:
		var face := theme.get_stylebox("normal", "Button") as StyleBoxFlat
		assert_not_null(face)
		assert_same(face, theme.get_stylebox("hover_pressed", "Button"))
		watch_signals(theme)
		face.bg_color = Color.MAGENTA
		assert_signal_emitted(theme, "changed")
	var next := SETTINGS.build("en", 100)
	assert_ne((next.get_stylebox("normal", "Button") as StyleBoxFlat).bg_color, Color.MAGENTA)
