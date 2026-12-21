extends "res://addons/gut/test.gd"

const ART := preload("res://scripts/data/ArtManifest.gd")
const PORTRAIT := "res://tests/fixtures/art/placement-portrait-left.svg"

func before_each() -> void:
	assert_true(ART.reload_placements())

func after_each() -> void:
	ART.reload_placements()

func test_missing_unknown_and_non_image_assets_return_no_texture() -> void:
	assert_null(ART.get_texture("not.registered"))
	ART.set_overlay_info("", "missing", "res://art/absent.png", Vector2i.ZERO, "missing")
	assert_null(ART.get_texture("missing"))
	ART.set_overlay_info("", "script", "res://scripts/data/ArtManifest.gd", Vector2i.ZERO, "preview")
	assert_null(ART.get_texture("script"))
	assert_has(ART.get_missing_art_report(), "missing")

func test_real_imported_texture_obeys_fixed_ui_dimensions() -> void:
	ART.set_overlay_info("", "portrait", PORTRAIT, Vector2i(320, 448), "preview")
	assert_not_null(ART.get_texture("portrait", Vector2i(320, 448)))
	assert_null(ART.get_texture("portrait", Vector2i(64, 64)))
	assert_eq(ART.get_expected_size(PORTRAIT), Vector2i(320, 448))
	assert_does_not_have(ART.get_missing_art_report(), "portrait")

func test_solo_and_pair_art_are_fixed_and_return_detached_lists() -> void:
	var solo := ART.get_scene_art("dating.solo.priscilla.day1.pre_challenge")
	var after := ART.get_scene_art("dating.solo.priscilla.day1.post_challenge")
	assert_eq(solo, after)
	assert_eq(solo.portraits, ["character.priscilla"])
	var pair := ART.get_scene_art("dating.group.priscilla_lavinia.day2.pre_challenge")
	assert_eq(pair.portraits, ["character.priscilla", "character.lavinia"])
	pair.portraits.clear()
	assert_eq(ART.get_scene_art("dating.group.priscilla_lavinia.day2.pre_challenge").portraits.size(), 2)

func test_retained_entries_and_reusable_presets_have_known_asset_ids() -> void:
	var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/manifests/dialogic_entries.json"))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ART.PLACEMENTS_PATH))
	for entry: Dictionary in entries.entries:
		# The shared ending ID is now explicitly bound by production DTL.
		var preset: String = "draft.ending" if entry.entry_id == "ending.alone.normal" else entry.entry_id
		assert_has(catalog.scenes, preset)
		var scene := ART.get_scene_art(preset)
		assert_has(catalog.assets, scene.background)
		assert_lte(scene.portraits.size(), 2)
		for portrait: String in scene.portraits:
			assert_has(catalog.assets, portrait)
		if not scene.cg.is_empty():
			assert_has(catalog.assets, scene.cg)
	assert_eq(ART.get_scene_art("not.registered"), {"background":"", "portraits":[], "cg":""})

func test_exact_ending_entries_keep_distinct_cg_bindings() -> void:
	var full := ART.get_scene_art("ending.priscilla.observer.full")
	var residue := ART.get_scene_art("ending.priscilla.observer.residue")
	assert_ne(full.cg, residue.cg)
	assert_eq(full.portraits, residue.portraits)
	assert_ne(ART.get_scene_art("draft.ending").cg, ART.get_scene_art("ending.alone.dark_mode").cg)

func test_preview_overrides_do_not_write_catalog_and_reload_discards_them() -> void:
	var original := FileAccess.get_file_as_string(ART.PLACEMENTS_PATH)
	ART.set_overlay_info("character", "priscilla", PORTRAIT, Vector2i(320, 448), "preview")
	assert_not_null(ART.get_texture("character.priscilla"))
	assert_eq(FileAccess.get_file_as_string(ART.PLACEMENTS_PATH), original)
	assert_true(ART.reload_placements())
	assert_ne(ART.get_asset_path("character.priscilla"), PORTRAIT)

func test_intro_art_presets_remain_available_by_id() -> void:
	for id: String in ["opening.day1", "tutorial.desktop_day1"]:
		assert_false(ART.get_scene_art(id).background.is_empty())

func test_shared_path_uses_first_sized_record_until_replaced_or_reloaded() -> void:
	ART.set_overlay_info("test", "first", PORTRAIT, Vector2i(320, 448), "preview")
	ART.set_overlay_info("test", "second", PORTRAIT, Vector2i(20, 30), "preview")
	assert_eq(ART.get_expected_size(PORTRAIT), Vector2i(320, 448))
	ART.set_overlay_info("test", "first", "res://icon.svg", Vector2i(128, 128), "preview")
	assert_eq(ART.get_expected_size(PORTRAIT), Vector2i(20, 30))
	assert_eq(ART.get_expected_size("res://icon.svg"), Vector2i(128, 128))
	assert_true(ART.reload_placements())
	assert_eq(ART.get_expected_size(PORTRAIT), Vector2i.ZERO)
	assert_false(ART.get_expected_art_paths().has("test.first"))

func test_scene_commands_keep_the_first_two_valid_portraits_and_replace_split_mode() -> void:
	var scenes: Dictionary = ART._catalog().scenes
	scenes["mixed"] = {"portraits": [null, "left", 4, "right", "extra"], "split_panels": true}
	var original := ART.make_scene_presentation("mixed")
	assert_eq(original.portraits, ["left", "right"])
	assert_true(original.split_panels)
	var result := ART.apply_presentation_commands([{"kind": "scene", "id": "not.registered"}], original)
	assert_true(result.ok)
	assert_false(result.value.state.split_panels)
	assert_eq(result.value.state.portraits, [])
	assert_eq(original.portraits, ["left", "right"])
	assert_true(original.split_panels)

func test_failed_reload_clears_scene_and_asset_lookups_until_recovery() -> void:
	var entry := "draft.reading.early"
	var scene := ART.get_scene_art(entry)
	var path := ART.get_asset_path("picture1")
	assert_true(ART.uses_split_panels(entry))
	assert_false(path.is_empty())
	assert_false(ART.reload_placements("res://tests/fixtures/art/missing.json"))
	assert_false(ART.uses_split_panels(entry))
	assert_eq(ART.get_scene_art(entry).portraits, [])
	assert_eq(ART.get_asset_path("picture1"), "")
	assert_true(ART.reload_placements())
	assert_eq(ART.get_scene_art(entry), scene)
	assert_eq(ART.get_asset_path("picture1"), path)

func test_repeated_placements_keep_independent_records() -> void:
	var scenes: Dictionary = ART._catalog().scenes
	var first := "dating.solo.priscilla.day1.pre_challenge"
	var second := "dating.solo.priscilla.day1.post_challenge"
	assert_eq(scenes[first], scenes[second])
	scenes[first].portraits.clear()
	assert_eq(ART.get_scene_art(second).portraits, ["character.priscilla"])

func test_invalid_catalogs_fail_without_retaining_data() -> void:
	var path := "user://packed-art-test.json"
	for data: Dictionary in [
		{"schema_version": 2, "assets": ["a", {"path": PORTRAIT}, "b", 0], "scenes": []},
		{"schema_version": 1, "assets": [], "scenes": {}},
		{"schema_version": 1, "assets": {}, "scenes": []},
		{"schema_version": 2, "assets": {}, "scenes": {}},
	]:
		assert_true(ART.reload_placements())
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		assert_false(ART.reload_placements(path))
		assert_true(ART.get_expected_art_paths().is_empty())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func test_packed_catalog_requires_a_bounded_exact_decoded_size() -> void:
	var reader := preload("res://scripts/data/PackedCatalog.gd")
	var path := "user://packed-catalog-%d.bin" % get_instance_id()
	var expected := {"schema_version": 1, "assets": {"picture1": "一"}, "scenes": {}}
	var bytes := var_to_bytes(expected)
	var packed := bytes.compress(FileAccess.COMPRESSION_ZSTD)
	for size: int in [0, 8 * 1024 * 1024 + 1, bytes.size() + 1, bytes.size()]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		assert_true(file.store_32(size))
		assert_true(file.store_buffer(packed))
		file.close()
		if size == bytes.size():
			assert_eq(var_to_bytes(reader.read(path)), bytes)
		else:
			assert_null(reader.read(path))
	assert_eq(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)), OK)

func test_replacing_catalog_refreshes_art_references_and_path_indexes_together() -> void:
	var commands := [{"kind": "scene", "id": "opening.day1"}]
	assert_true(ART.validate_presentation_commands(commands).ok)
	var title := ART.get_asset_path("ui.title")
	assert_ne(ART.get_expected_size(title), Vector2i.ZERO)
	var original := ART._catalog()
	ART._placements = {"schema_version": 1, "assets": {"portrait": {"path": PORTRAIT, "size": [320, 448]}},
		"scenes": {"opening.day1": {"background": "missing", "portraits": ["portrait"]}}}
	assert_eq(ART.get_scene_art("opening.day1").portraits, ["portrait"])
	assert_eq(ART.validate_presentation_commands(commands).reference, "missing")
	assert_eq(ART.get_expected_size(title), Vector2i.ZERO)
	assert_eq(ART.get_expected_size(PORTRAIT), Vector2i(320, 448))
	ART.set_overlay_info("", "missing", PORTRAIT, Vector2i(320, 448), "preview")
	assert_true(ART.validate_presentation_commands(commands).ok)
	ART._placements = original
	assert_true(ART.validate_presentation_commands(commands).ok)
	assert_eq(ART.get_asset_path("missing"), "")
	assert_ne(ART.get_expected_size(title), Vector2i.ZERO)

func test_failed_reload_clears_scenes_and_allows_new_preview_assets() -> void:
	assert_false(ART.reload_placements("user://nonexistent-placement-fixture.json"))
	assert_eq(ART.get_scene_art("opening.day1").background, "")
	assert_eq(ART.get_asset_path("ui.title"), "")
	ART.set_overlay_info("", "portrait", PORTRAIT, Vector2i(320, 448), "preview")
	assert_eq(ART.get_expected_art_paths(), {"portrait": PORTRAIT})
	assert_eq(ART._catalog().assets.portrait.path, PORTRAIT)
