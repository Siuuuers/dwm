extends "res://addons/gut/test.gd"
const MANAGER := preload("res://autoload/LocalizationManager.gd")
const CATALOG := preload("res://scripts/localization/LocalizationCatalog.gd")
const ROOT := preload("res://scripts/ui/LocalePresentationRoot.gd")

func test_font_paths_cover_real_fallbacks_and_are_detached() -> void:
	var loaded: Dictionary = CATALOG.load_bundle()
	assert_true(loaded.get("ok", false))
	var owner := MANAGER.new()
	owner._catalog_store = loaded.value
	owner._readiness = &"ready"
	var expected := {"project_default": [], "ja_pixel": ["fonts/ja.tres"], "ko_pixel": ["fonts/ko.tres"]}
	for id: String in expected:
		var actual: Dictionary = owner.get_font_paths(id)
		assert_eq(actual.value, expected[id])
		actual.value.clear()
		assert_eq(owner.get_font_paths(id).value, expected[id], "callers cannot mutate catalog paths")
	loaded.value.manifest.font_profiles.append({"id": "paired", "font_files": ["fonts/ja.tres"], "fallback_profile": "ko_pixel"})
	assert_eq(owner.get_font_paths("paired").value, ["fonts/ja.tres", "fonts/ko.tres"])
	assert_eq(owner.get_font_paths("missing").get("code"), &"unknown_font_profile")
	owner._readiness = &"failed"
	assert_eq(owner.get_font_paths("missing").get("code"), &"localization_not_ready")
	owner.free()


func test_real_pending_root_can_prepare_fonts_during_initialization() -> void:
	var files := preload("res://tests/support/FakeFileOps.gd").new()
	var storage := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new("font-test", files)
	var profile := preload("res://autoload/ProfileManager.gd").new()
	assert_true(profile.initialize(storage).get("ok", false))
	var owner := MANAGER.new()
	var target := Control.new()
	var presentation := ROOT.new()
	presentation._target = target
	presentation._localization = owner
	assert_true(owner.register_presentation_root(presentation).get("ok", false))
	var initialized: Dictionary = owner.initialize(profile)
	assert_true(initialized.get("ok", false), str(initialized))
	assert_not_null(target.theme)
	assert_eq(owner.get_readiness(), &"ready")
	assert_eq(target.layout_direction, Control.LAYOUT_DIRECTION_LTR)
	presentation.free()
	target.free()
	owner.free()
	profile.free()

func test_rollback_restores_the_prior_theme_after_switching_fonts() -> void:
	var root := ROOT.new()
	var target := Control.new()
	root._target = target
	var initial := Theme.new()
	initial.default_font_size = 21
	target.theme = initial
	var backup := root.capture_presentation_state()
	var plan := root.prepare_presentation({"locale_id": "en", "layout_direction": "rtl",
		"font_profile": "latin", "font_style": "pixel", "text_size": 100})
	assert_true(plan.ok, str(plan))
	if plan.ok:
		assert_true(root.apply_presentation_silent(plan.value).ok)
		assert_same(target.theme, plan.value.theme)
		var same_face := root.prepare_presentation({"locale_id": "en", "layout_direction": "ltr",
			"font_style": "pixel", "text_size": 100})
		assert_same(same_face.value.theme, target.theme, "direction changes reuse the installed font")
		assert_ne(target.theme, initial)
		assert_null(initial.default_font)
		assert_eq(target.layout_direction, Control.LAYOUT_DIRECTION_RTL)
		assert_true(root.rollback_presentation_silent(backup).ok)
		assert_same(target.theme, initial)
		assert_eq(target.theme.default_font_size, 21)
	root.free()
	target.free()

func test_manifest_variations_use_the_matching_collection_faces() -> void:
	var typography := preload("res://scripts/ui/UiTypography.gd")
	for locale: String in ["ja", "ko"]:
		var variation := load("res://localization/fonts/" + locale + ".tres") as FontVariation
		assert_not_null(variation)
		if variation == null: continue
		var face := typography.font(locale, 100) as FontFile
		assert_eq(variation.variation_face_index, face.get_face_index(0))
		assert_same(variation.base_font, face.get_meta(&"collection"))
		assert_true(variation.has_char(("あ" if locale == "ja" else "한").unicode_at(0)))
