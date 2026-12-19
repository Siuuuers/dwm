extends GutTest
## Run against an imported debug project with DWM_TEST_ROOT set as in the cloud suite.
## Copy this file unchanged to the comparison revision. Timings are diagnostic only.
const ART := preload("res://scripts/data/ArtManifest.gd")

func test_gallery_and_catalog_lookups() -> void:
	assert_true(ART.reload_placements())
	var picture := ART.get_texture("picture1")
	assert_not_null(picture)
	var paths := ART.get_expected_art_paths().values()
	assert_gt(paths.size(), 0)
	for sample in 5:
		var start := Time.get_ticks_usec()
		var matches := 0
		for i in 100000:
			if ART.get_texture("picture1") == picture: matches += 1
		var elapsed := Time.get_ticks_usec() - start
		assert_eq(matches, 100000)
		start = Time.get_ticks_usec()
		var sized := 0
		for path: String in paths:
			if ART.get_expected_size(path) != Vector2i.ZERO: sized += 1
		var lookup := Time.get_ticks_usec() - start
		assert_gt(sized, 0)
		print("sample=%d gallery_us=%d catalog_us=%d paths=%d sized=%d" % [
			sample, elapsed, lookup, paths.size(), sized])
	ART.reload_placements()

func test_reload_placements() -> void:
	assert_true(ART.reload_placements())
	var expected := var_to_bytes(ART._catalog())
	for sample in 9:
		var start := Time.get_ticks_usec()
		var loaded := 0
		for i in 25:
			if ART.reload_placements(): loaded += 1
		var elapsed := Time.get_ticks_usec() - start
		assert_eq(loaded, 25)
		assert_eq(var_to_bytes(ART._catalog()), expected)
		print("sample=%d reload_25_us=%d" % [sample, elapsed])
