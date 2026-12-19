extends SceneTree

const CATALOG := preload("res://scripts/localization/LocalizationCatalog.gd")
const MANAGER := preload("res://autoload/LocalizationManager.gd")
const FORMAT_DIGEST := "7a9be534a1e41315e47b210fbe58d4a2e120e4a9aa74aff52f2917c75da8fadc"


func _initialize() -> void:
	var manager := MANAGER.new()
	var passed := _measure(manager)
	manager.free()
	quit(0 if passed else 1)


func _measure(manager: MANAGER) -> bool:
	var loaded := CATALOG.load_bundle()
	if not loaded.ok: return false
	var params := {"remaining": 1, "max": 2}
	var expected := {}
	manager._catalog_store = loaded.value
	var catalogs: Dictionary = loaded.value.catalogs
	for locale: String in catalogs:
		var catalog: Dictionary = catalogs[locale]
		if catalog.schema_version == 1:
			var messages := {}
			for row: Dictionary in catalog.messages:
				messages[row.id] = row.text
			catalogs[locale] = messages
		else:
			catalogs[locale] = catalog.messages
		manager._locale_id = locale
		expected[locale] = manager.t("hud.minesweeper_rounds", params)
	if JSON.stringify(expected).sha256_text() != FORMAT_DIGEST:
		push_error("Unexpected localized round counts")
		return false
	for sample in 17:
		var start := Time.get_ticks_usec()
		for i in 40:
			if not CATALOG.load_bundle().ok: return false
		var load_us := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for locale: String in expected:
			manager._locale_id = locale
			for i in 2000:
				if manager.t("hud.minesweeper_rounds", params) != expected[locale]: return false
		print("sample=%d load_us=%d format_us=%d" % [sample, load_us, Time.get_ticks_usec() - start])
	return true
