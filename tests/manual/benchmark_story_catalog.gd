extends SceneTree

const MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")
const STORY := preload("res://scripts/localization/StoryLocalization.gd")
const TRANSLATIONS := ["ja", "ko", "zh_CN", "zh_HK"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not MANIFEST.scene_registration().ok or not _measure():
		push_error("Story catalog benchmark failed")
		quit(1)
		return
	await root.get_node("ApplicationBootstrap").request_quit()


func _measure() -> bool:
	var before := OS.get_static_memory_usage()
	for sample in 35:
		STORY._catalogs.clear()
		var start := Time.get_ticks_usec()
		STORY.catalog("en")
		var english := Time.get_ticks_usec()
		for locale: String in TRANSLATIONS:
			STORY.catalog(locale)
		var end := Time.get_ticks_usec()
		var retained := OS.get_static_memory_usage() - before
		print("sample=%d english_us=%d translations_us=%d total_us=%d retained_bytes=%d" % [
			sample, english - start, end - english, end - start, retained])
	var source := STORY.catalog("en")
	if source.is_empty(): return false
	for locale: String in STORY.LOCALES:
		var catalog := STORY.catalog(locale)
		if catalog.keys() != source.keys(): return false
		for key: String in source:
			if STORY.text(locale, key, source[key]) != catalog[key]: return false
			if STORY.has_translation(locale, key, source[key] + "!"): return false
		print("locale=%s entries=%d sha256=%s" % [
			locale, catalog.size(), JSON.stringify(catalog, "", false).sha256_text()])
	return true
