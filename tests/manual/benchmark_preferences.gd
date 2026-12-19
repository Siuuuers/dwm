extends SceneTree

const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const MANAGER := preload("res://autoload/ProfileManager.gd")
const REGISTRY := preload("res://scripts/settings/SettingsPreferenceRegistry.gd")
const SCHEMA := preload("res://scripts/profile/ProfileSchema.gd")


func _initialize() -> void:
	var manager := MANAGER.new()
	var passed := _measure(manager)
	manager.free()
	quit(0 if passed else 1)


func _measure(manager: MANAGER) -> bool:
	var before := SCHEMA.make_defaults()
	var after := before.duplicate(true)
	after.preferences.audio.music_volume = 0.5
	after.preferences.reading.skip_mode = "all_text"
	manager._profile = before
	var paths: Array[StringName] = []
	for record in REGISTRY.RECORDS:
		paths.append(record.path)
		if manager.get_preference(record.path) != record.default_value: return false
	var expected := [
		{"kind": &"preference", "id": &"preferences.audio.music_volume", "value": 0.5},
		{"kind": &"preference", "id": &"preferences.reading.skip_mode", "value": "all_text"},
	]
	var reference := WRITER._emit(before)
	if not reference.ok or reference.get("round_trip_failed", false): return false
	for sample in 17:
		var start := Time.get_ticks_usec()
		for i in 500:
			for path in paths:
				manager.get_preference(path)
		var read_us := Time.get_ticks_usec() - start
		var publication: Dictionary
		start = Time.get_ticks_usec()
		for i in 200:
			publication = manager._build_publication(before, after)
		var publish_us := Time.get_ticks_usec() - start
		if publication.changes != expected: return false
		var encoded: Dictionary
		start = Time.get_ticks_usec()
		for i in 33:
			encoded = WRITER.stringify(before)
		var encode_us := Time.get_ticks_usec() - start
		if encoded != reference: return false
		print("sample=%d paths=%d read_us=%d publish_us=%d encode_33_us=%d" % [
			sample, paths.size(), read_us, publish_us, encode_us])
	return true
