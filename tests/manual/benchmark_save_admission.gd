extends SceneTree

const FIXTURE := preload("res://tests/support/SceneRunSaveFixture.gd")
const SCOPE := preload("res://tests/support/SceneValidationScope.gd")
const MANAGER := preload("res://autoload/SaveManager.gd")
const SCHEMA := preload("res://scripts/infrastructure/save/SaveDocumentSchema.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const LOCATOR := {"kind": "slot", "slot_id": 1}
const INPUTS := {
	0: "986736af1ae56ba990831fafadf5b81adb1aa99153b1619eae71b25a87e30911",
	16: "0c6e4aa6ed8b2d78046c59eaf29c919f720fab7d1d379875ca93787ccc369f9e",
}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var isolated := OS.get_environment("DWM_TEST_ROOT").simplify_path().trim_suffix("/")
	var allowed := ProjectSettings.globalize_path("res://.godot/phase2r_tests").simplify_path()
	if not isolated.begins_with(allowed + "/") or not OS.get_user_data_dir().simplify_path().begins_with(isolated + "/"):
		push_error("Use isolated user data under DWM_TEST_ROOT")
		quit(1)
		return
	var scope := SCOPE.new()
	scope.install(true)
	var fixture := FIXTURE.new()
	var setup := fixture.setup(self)
	var passed: bool = setup.ok and _measure(fixture.snapshot)
	fixture.close()
	scope.restore()
	if not passed: push_error("Save admission benchmark failed" if setup.ok else str(setup))
	quit(0 if passed else 1)

func _measure(source: Dictionary) -> bool:
	var journal := []
	for index in range(INPUTS.keys().max() + 1):
		var snapshot := source.duplicate(true)
		snapshot.checkpoint_sequence = index + 2
		snapshot.checkpoint_id = "%s:%d" % [snapshot.run_id, snapshot.checkpoint_sequence]
		var current := {"checkpoint_kind": "safe_marker", "snapshot": snapshot}
		if INPUTS.has(index):
			var built := SCHEMA.build(&"slot", 1, &"manual", current, journal)
			if not built.ok: return false
			var encoded := WRITER.stringify(built.value)
			if not encoded.ok: return false
			if encoded.value.sha256_text() != INPUTS[index]:
				push_error("Changed fixture for %d journal entries: %s" % [index, encoded.value.sha256_text()])
				return false
			var manager := MANAGER.new()
			var passed := _sample(manager, encoded.value, index)
			manager.free()
			if not passed: return false
		journal.append(current)
	return true

func _sample(manager: Node, text: String, count: int) -> bool:
	var samples := {"parse_us": [], "admit_us": [], "lookup_and_bundle_us": []}
	for attempt in 23:
		var start := Time.get_ticks_usec()
		var parsed := StrictJson.parse_object(text, true)
		var split := Time.get_ticks_usec()
		if not parsed.ok: return false
		var admitted := SCHEMA.admit_document(parsed.value, LOCATOR)
		var end := Time.get_ticks_usec()
		if not admitted.ok or not WRITER._deep_same(admitted.value, parsed.value): return false
		var facts := {}
		var lookup := Time.get_ticks_usec()
		var cached: Dictionary = manager._parsed_document_view(text, facts)
		if not cached.ok: return false
		var loaded := SCHEMA.load_current_bundle(cached.value, facts.integral_float)
		var finish := Time.get_ticks_usec()
		if not loaded.ok or not WRITER._deep_same(loaded.value, parsed.value.current_snapshot): return false
		if attempt < 2: continue
		samples.parse_us.append(split - start)
		samples.admit_us.append(end - split)
		samples.lookup_and_bundle_us.append(finish - lookup)
	var report := {"journal": count, "bytes": text.to_utf8_buffer().size(), "sha256": INPUTS[count],
		"cache_disabled": OS.get_environment("DWM_SAVE_PARSE_CACHE_DISABLED") == "1"}
	for phase: String in samples:
		samples[phase].sort()
		report[phase] = samples[phase][samples[phase].size() / 2]
	print("SAVE_ADMISSION_MEDIANS ", JSON.stringify(report))
	return true
