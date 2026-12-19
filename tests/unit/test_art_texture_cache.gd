extends "res://addons/gut/test.gd"
const ART := preload("res://scripts/data/ArtManifest.gd")

func after_each() -> void:
	ART.reload_placements()

func test_cached_picture_retains_size_checks_and_replacement_ownership() -> void:
	assert_true(ART.reload_placements())
	var original := ART.get_texture("picture1")
	assert_not_null(original)
	if original == null: return
	assert_same(ART.get_texture("picture1", Vector2i(original.get_size())), original)
	assert_null(ART.get_texture("picture1", Vector2i(1, 1)))
	assert_same(ART.get_texture("picture1"), original)
	ART.set_overlay_info("", "picture1", "res://icon.svg", Vector2i(128, 128), "fixture")
	assert_false(ART._gallery_textures.has("picture1"))
	var replacement := ART.get_texture("picture1")
	assert_not_null(replacement)
	if replacement == null: return
	assert_eq(replacement.resource_path, "res://icon.svg")
	assert_ne(replacement, original)
	assert_same(ART.get_texture("picture1"), replacement)
	assert_true(ART.reload_placements())
	assert_true(ART._gallery_textures.is_empty())
	assert_same(ART.get_texture("picture1"), original)

func test_rejected_size_and_failed_reload_do_not_retain_a_picture() -> void:
	assert_true(ART.reload_placements())
	assert_null(ART.get_texture("picture1", Vector2i.ONE))
	assert_true(ART._gallery_textures.is_empty())
	assert_not_null(ART.get_texture("picture1"))
	assert_false(ART.reload_placements("res://missing-placements.json"))
	assert_null(ART.get_texture("picture1"))
	assert_true(ART._gallery_textures.is_empty())

func test_cached_non_gallery_texture_checks_size_without_extending_lifetime() -> void:
	const PATH := "res://tests/fixtures/art/placement-portrait-left.svg"
	ART.set_overlay_info("", "preview", PATH, Vector2i(320, 448), "fixture")
	var loaded := load(PATH) as Texture2D
	assert_not_null(loaded)
	assert_same(ART.get_texture("preview", Vector2i(320, 448)), loaded)
	assert_null(ART.get_texture("preview", Vector2i.ONE))
	assert_false(ART._gallery_textures.has("preview"))
	var reference: WeakRef = weakref(loaded)
	loaded = null
	assert_null(reference.get_ref())

func test_missing_path_accepts_late_texture_and_resets_with_placements() -> void:
	const PATH := "res://tests/fixtures/art/optional-late.png"
	ART.set_overlay_info("", "preview", PATH, Vector2i.ONE, "fixture")
	assert_null(ART.get_texture("preview"))
	assert_true(ART._missing_paths.has(PATH))
	assert_null(ART.get_texture("preview"))
	var replacement := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	replacement.take_over_path(PATH)
	assert_null(ART.get_texture("preview", Vector2i(2, 2)))
	assert_same(ART.get_texture("preview", Vector2i.ONE), replacement)
	replacement = null
	assert_null(ART.get_texture("preview"))
	ART.set_overlay_info("", "preview", "res://icon.svg", Vector2i(128, 128), "fixture")
	assert_false(ART._missing_paths.has(PATH))
	assert_not_null(ART.get_texture("preview"))
	ART.set_overlay_info("", "preview", PATH, Vector2i.ONE, "fixture")
	assert_null(ART.get_texture("preview"))
	assert_false(ART.reload_placements("res://missing-placements.json"))
	assert_true(ART._missing_paths.is_empty())

func test_gallery_path_lookup_preserves_alias_order_and_tracks_replacements() -> void:
	assert_true(ART.reload_placements())
	var first := ART.get_asset_path("picture1")
	var second := ART.get_asset_path("picture2")
	assert_eq(ART.gallery_ids_for_path(first), ["picture1"])
	assert_true(ART.gallery_ids_for_path(first).is_read_only())
	assert_true(ART.gallery_ids_for_path("res://icon.svg").is_read_only())
	ART.set_overlay_info("", "picture2", first, Vector2i.ZERO, "fixture")
	assert_eq(ART.gallery_ids_for_path(first), ["picture1", "picture2"])
	assert_eq(ART.gallery_ids_for_path(second), [])
	assert_true(ART.reload_placements())
	assert_eq(ART.gallery_ids_for_path(first), ["picture1"])
	assert_eq(ART.gallery_ids_for_path(second), ["picture2"])
	assert_false(ART.reload_placements("res://missing-placements.json"))
	assert_eq(ART.gallery_ids_for_path(first), [])

func test_painting_jpegs_match_imported_rgb_pixels() -> void:
	assert_true(ART.reload_placements())
	var paths := ART.get_expected_art_paths()
	var seen := {}
	for id: String in paths:
		var path: String = paths[id]
		if not path.begins_with("res://art/environments/paintings/") or not path.ends_with(".jpg") or seen.has(path): continue
		seen[path] = true
		var imported := ART.get_texture(id, ART.get_expected_size(path))
		assert_not_null(imported, path)
		if imported == null: continue
		var source := Image.new()
		assert_eq(source.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path)), OK, path)
		var image := imported.get_image()
		assert_eq(image.get_size(), source.get_size(), path)
		assert_eq(image.get_format(), source.get_format(), path)
		assert_false(image.has_mipmaps(), path)
		assert_true(image.get_data() == source.get_data(), path)
	assert_gt(seen.size(), 0)
