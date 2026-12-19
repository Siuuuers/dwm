extends "res://addons/gut/test.gd"
const ADAPTER := preload("res://scripts/narrative/DialogicRuntimeAdapter.gd")
const PATH := "res://tests/fixtures/dialogic/_scene_compiler_cache_probe.dtl"
const COUNTED_PATH := "res://tests/fixtures/dialogic/_scene_compiler_cache_probe.counted_timeline"
const MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")
const STRICT := preload("res://scripts/validation/StrictJson.gd")
const SESSION := preload("res://scripts/narrative/SoloReadingSession.gd")
const SCOPE := preload("res://tests/support/SceneValidationScope.gd")
const READING := preload("res://tests/support/SceneDayReadingFixture.gd")
const SHARED_SOURCE := "label first\n\\TEST first. #id:line.cache.one\nlabel first.marker\nreturn\nlabel second\n\\TEST second. #id:line.cache.two\nreturn\n"
const CALLABLES := ["first", "second"]


class CountingTimelineLoader extends ResourceFormatLoader:
	var loads := 0

	func _get_recognized_extensions() -> PackedStringArray:
		return PackedStringArray(["counted_timeline"])

	func _get_resource_type(_path: String) -> String:
		return "Resource"

	func _handles_type(type: StringName) -> bool:
		return ClassDB.is_parent_class(type, "Resource")

	func _load(path: String, _original_path: String, _use_sub_threads: bool, _cache_mode: int) -> Variant:
		loads += 1
		var text := FileAccess.get_file_as_string(path)
		if text.begins_with("not a timeline"): return Resource.new()
		var timeline := DialogicTimeline.new()
		timeline.from_text(text)
		return timeline

var _counting_loader: CountingTimelineLoader
var _translation: Translation
var _translation_enabled_before: Variant
var _translation_setting_existed := false
var _locale_before := ""
var _scope: RefCounted
var _prepared_before: Dictionary

func before_each() -> void:
	_prepared_before = SESSION._prepared_scene_configuration
	SESSION._prepared_scene_configuration = {}
	_translation_setting_existed = ProjectSettings.has_setting("dialogic/translation/enabled")
	_translation_enabled_before = ProjectSettings.get_setting("dialogic/translation/enabled", false)
	_locale_before = TranslationServer.get_locale()
	ProjectSettings.set_setting("dialogic/translation/enabled", false)

func _write(text: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string(text)
	file.close()

func after_each() -> void:
	if _scope != null:
		_scope.restore()
		_scope = null
	SESSION._prepared_scene_configuration = _prepared_before
	if _translation != null:
		TranslationServer.remove_translation(_translation)
		_translation = null
	TranslationServer.set_locale(_locale_before)
	ProjectSettings.set_setting("dialogic/translation/enabled", _translation_enabled_before if _translation_setting_existed else null)
	DirAccess.remove_absolute(PATH)
	ADAPTER._scene_compile_cache.erase(PATH)
	DirAccess.remove_absolute(COUNTED_PATH)
	ADAPTER._scene_compile_cache.erase(COUNTED_PATH)
	if _counting_loader != null:
		ResourceLoader.remove_resource_format_loader(_counting_loader)
		_counting_loader = null

func _write_counted(text: String) -> void:
	var file := FileAccess.open(COUNTED_PATH, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string(text)
	file.close()

func test_resource_type_is_checked_once_per_physical_revision_across_entries() -> void:
	_counting_loader = CountingTimelineLoader.new()
	ResourceLoader.add_resource_format_loader(_counting_loader, true)
	var original := "label first\n\\TEST first. #id:line.cache.one\nreturn\nlabel second\n\\TEST second. #id:line.cache.two\nreturn\n"
	_write_counted(original)
	var first: Dictionary = ADAPTER.compile_scene_programme(COUNTED_PATH, "first", ["first", "second"])
	assert_true(first.ok, "supported timeline loaders are not restricted to the dtl extension")
	assert_true(ADAPTER.compile_scene_programme(COUNTED_PATH, "second", ["first", "second"]).ok)
	assert_eq(ADAPTER.compile_scene_programme(COUNTED_PATH, "first", ["first", "second"]), first)
	assert_eq(_counting_loader.loads, 1, "separate entries and repeat calls share the physical type check")
	_write_counted(original.replace("TEST first.", "TEST changed."))
	var changed: Dictionary = ADAPTER.compile_scene_programme(COUNTED_PATH, "first", ["first", "second"])
	assert_true(changed.ok)
	assert_eq(_counting_loader.loads, 2, "changed physical bytes require a new loader check")
	if first.ok and changed.ok: assert_ne(first.value.content_sha256, changed.value.content_sha256)
	_write_counted("not a timeline")
	var refused: Dictionary = ADAPTER.compile_scene_programme(COUNTED_PATH, "first", ["first", "second"])
	assert_false(refused.ok)
	assert_eq(refused.code, &"scene_programme_unavailable")
	assert_eq(_counting_loader.loads, 3, "a replacement of the wrong resource type is rejected")

func test_packed_and_plain_timelines_compile_identically_and_detect_edits() -> void:
	_write(SHARED_SOURCE)
	var expected := ADAPTER.compile_scene_programme(PATH, "first", CALLABLES)
	assert_true(expected.ok)
	var raw := SHARED_SOURCE.to_utf8_buffer()
	var packed := PackedByteArray([255, 68, 84, 76, 0, 0, 0, 0])
	packed.encode_u32(4, raw.size())
	packed.append_array(raw.compress(FileAccess.COMPRESSION_DEFLATE))
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_buffer(packed)
	file.close()
	var timeline := ResourceLoader.load(PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as DialogicTimeline
	assert_not_null(timeline)
	if timeline == null: return
	assert_eq("\n".join(timeline.events), SHARED_SOURCE)
	var compiled := ADAPTER.compile_scene_programme(PATH, "first", CALLABLES)
	assert_eq(compiled, expected)
	assert_false(is_same(compiled, expected))
	_write(SHARED_SOURCE.replace("TEST first.", "TEST changed."))
	var changed := ADAPTER.compile_scene_programme(PATH, "first", CALLABLES)
	assert_true(changed.ok)
	assert_ne(changed.value.content_sha256, compiled.value.content_sha256)
	assert_eq(DialogicTimelineFormatLoader.source_text(packed.slice(0, 7)), "")
	packed.encode_u32(4, 8 * 1024 * 1024 + 1)
	assert_eq(DialogicTimelineFormatLoader.source_text(packed), "")

func test_compiled_values_are_read_only_and_follow_physical_source_and_arguments() -> void:
	var original := "label cache\n\\TEST first. #id:line.cache.one\nreturn\n"
	_write(original)
	var first: Dictionary = ADAPTER.compile_scene_programme(PATH, "cache", ["cache"])
	assert_true(first.ok)
	if not first.ok: return
	var pristine := first
	assert_true(first.value.nodes.is_read_only())
	assert_eq(ADAPTER.compile_scene_programme(PATH, "cache", ["cache"]), pristine,
		"compiled nodes remain stable for the same source")
	var changed_markers: Dictionary = ADAPTER.compile_scene_programme(PATH, "cache", ["cache"],
		[{"label": "missing", "marker_id": "missing"}])
	assert_false(changed_markers.ok, "marker arguments are not interchangeable")
	assert_false(ADAPTER.compile_scene_programme(PATH, "cache", []).ok,
		"callable labels still authorize the selected entry")
	_write(original.replace("TEST first.", "TEST changed."))
	var changed: Dictionary = ADAPTER.compile_scene_programme(PATH, "cache", ["cache"])
	assert_true(changed.ok)
	if not changed.ok: return
	assert_ne(changed.value.content_sha256, pristine.value.content_sha256)
	assert_ne(changed.value.program_sha256, pristine.value.program_sha256,
		"changed bytes compile fresh even while ResourceLoader retains the old resource")
	_write("label cache\n\\TEST missing stable id.\nreturn\n")
	assert_false(ADAPTER.compile_scene_programme(PATH, "cache", ["cache"]).ok,
		"malformed replacement cannot reuse previously valid output")
	_write(original)
	assert_eq(ADAPTER.compile_scene_programme(PATH, "cache", ["cache"]), pristine)
	DirAccess.remove_absolute(PATH)
	assert_false(ADAPTER.compile_scene_programme(PATH, "cache", ["cache"]).ok,
		"deleted source cannot reuse a valid cache")

func _registration_compile(entry: String, scope: Dictionary, markers: Array = [],
		callables: Array = CALLABLES) -> Dictionary:
	return ADAPTER._compile_scene_programme_in_registration(PATH, entry, callables, markers, scope)

func test_shared_source_preserves_each_entry_graph_native_indices_hashes_and_detachment() -> void:
	_write(SHARED_SOURCE)
	var marker := {"label": "first.marker", "marker_id": "first.control", "kind": "scene.transition"}
	var first: Dictionary = ADAPTER.compile_scene_programme(PATH, "first", CALLABLES, [marker])
	var second: Dictionary = ADAPTER.compile_scene_programme(PATH, "second", CALLABLES)
	assert_true(first.ok)
	assert_true(second.ok)
	if not first.ok or not second.ok: return
	assert_eq(first.value.native_indices, [1, 2, 3], "held marker remains at its actual native event")
	assert_eq(second.value.native_indices, [5, 6], "second entry retains full-file native indices")
	assert_eq(first.value.nodes, [{"kind": "caption", "line_id": "line.cache.one", "next": 1},
		{"kind": "control", "marker_id": "first.control"}, {"kind": "completion"}])
	assert_eq(second.value.nodes, [{"kind": "caption", "line_id": "line.cache.two", "next": 1},
		{"kind": "completion"}])
	assert_eq(first.value.content_sha256, SHARED_SOURCE.sha256_text())
	assert_eq(second.value.content_sha256, first.value.content_sha256)
	assert_ne(first.value.program_sha256, second.value.program_sha256)
	# Establish public API expectations, then exercise new entry projections in one scope.
	ADAPTER._scene_compile_cache.erase(PATH)
	var scope := {}
	var shared_first := _registration_compile("first", scope, [marker])
	assert_eq(shared_first, first)
	assert_eq(_registration_compile("second", scope), second)
	assert_true(shared_first.value.nodes.is_read_only())
	assert_true(shared_first.value.events.is_read_only())
	assert_true(is_same(_registration_compile("first", scope, [marker]), shared_first))
	var alternate_marker := marker.duplicate(true)
	alternate_marker.marker_id = "alternate.control"
	var alternate := _registration_compile("first", scope, [alternate_marker])
	assert_true(alternate.ok)
	if alternate.ok:
		assert_eq(alternate.value.nodes[1].marker_id, "alternate.control", "parsed source cannot retain another entry's marker projection")
		assert_eq(alternate.value.program_sha256, first.value.program_sha256, "marker identity does not change authored event bytes")
	var wider := _registration_compile("first", scope, [], ["first"])
	assert_true(wider.ok)
	if wider.ok:
		assert_eq(wider.value.native_indices, [1, 3, 5, 6], "callable labels determine the selected entry boundary")
		assert_ne(wider.value.program_sha256, first.value.program_sha256)
	assert_false(_registration_compile("first", scope, [], []).ok, "a prior parse cannot authorize a non-callable entry")

func test_position_lookup_separates_captions_from_ambiguous_controls() -> void:
	_write(SHARED_SOURCE.replace("label first.marker", "label first.marker\nlabel another.marker"))
	var markers := [{"label": "first.marker", "marker_id": "line.cache.one"},
		{"label": "another.marker", "marker_id": "line.cache.one"}]
	var compiled := _registration_compile("first", {}, markers)
	assert_true(compiled.ok, str(compiled))
	if not compiled.ok: return
	assert_eq(compiled.value.caption_nodes, {"line.cache.one": 0})
	assert_eq(compiled.value.control_nodes, {"line.cache.one": null})
	assert_true(compiled.value.caption_nodes.is_read_only())
	assert_true(compiled.value.control_nodes.is_read_only())

func test_invalid_sibling_is_refused_only_when_selected_from_shared_source() -> void:
	_write(SHARED_SOURCE.replace("TEST second. #id:line.cache.two", "TEST missing stable ID."))
	var scope := {}
	assert_true(_registration_compile("first", scope).ok, "unselected invalid text does not invalidate a separate entry")
	var invalid := _registration_compile("second", scope)
	assert_false(invalid.ok, "shared parsing does not skip entry-specific validation")
	assert_eq(invalid.code, &"scene_text_invalid")
	assert_false(_registration_compile("first", scope, [{"label": "missing", "marker_id": "missing"}]).ok,
		"each projection still checks its own marker labels")

func test_repeated_entry_beyond_another_callable_keeps_the_first_error() -> void:
	var text := SHARED_SOURCE + "label first\nreturn\n"
	_write(text)
	var scope := {}
	assert_true(_registration_compile("second", scope).ok)
	var repeated := _registration_compile("first", scope)
	assert_eq(repeated.code, &"scene_label_duplicate")
	assert_eq(repeated.line, 8)
	_write(text.replace("TEST first. #id:line.cache.one", "TEST missing stable ID."))
	var malformed := _registration_compile("first", scope)
	assert_eq(malformed.code, &"scene_text_invalid")
	assert_eq(malformed.line, 2)

func test_missing_marker_after_a_short_entry_uses_the_original_end_line() -> void:
	_write(SHARED_SOURCE)
	var result := _registration_compile("first", {}, [{"label": "missing", "marker_id": "missing"}])
	assert_eq(result.code, &"scene_marker_missing")
	assert_eq(result.line, 7)

func test_shared_source_reports_first_nonblank_event_line_after_edits() -> void:
	var scope := {}
	for extra in [0, 2, 1]:
		var text := SHARED_SOURCE.replace("\\TEST second. #id:line.cache.two", "\n".repeat(extra) + "\\TEST missing stable ID.")
		_write(text)
		var first := _registration_compile("first", scope)
		assert_true(first.ok)
		assert_eq(first.value.content_sha256, text.sha256_text())
		var second := _registration_compile("second", scope)
		assert_false(second.ok)
		assert_eq(second.code, &"scene_text_invalid")
		assert_eq(second.line, 6 + extra)
		assert_eq(second.message, "%s:%d: scene_text_invalid" % [PATH, 6 + extra])

func test_registration_scope_observes_changed_and_deleted_physical_source() -> void:
	_write(SHARED_SOURCE)
	var scope := {}
	var first := _registration_compile("first", scope)
	assert_true(first.ok)
	var changed_source := SHARED_SOURCE.replace("TEST second.", "TEST replacement.")
	_write(changed_source)
	var changed := _registration_compile("second", scope)
	assert_true(changed.ok)
	if changed.ok:
		assert_eq(changed.value.content_sha256, changed_source.sha256_text())
		assert_eq(changed.value.events[1].text, "TEST replacement.")
		assert_ne(changed.value.content_sha256, first.value.content_sha256)
	_write("label second\n\\TEST malformed replacement.\nreturn\n")
	assert_false(_registration_compile("second", scope).ok, "changed malformed bytes cannot reuse the earlier parse")
	DirAccess.remove_absolute(PATH)
	assert_false(_registration_compile("first", scope).ok, "deleted source cannot be supplied by the scope")

func test_translation_changes_are_fresh_even_with_the_same_registration_scope() -> void:
	_write(SHARED_SOURCE)
	var scope := {}
	var original := _registration_compile("first", scope)
	assert_true(original.ok)
	ProjectSettings.set_setting("dialogic/translation/enabled", true)
	_translation = Translation.new()
	_translation.set_locale("en")
	_translation.add_message("Text/line.cache.one/text", "TEST translated once.")
	TranslationServer.add_translation(_translation)
	TranslationServer.set_locale("en")
	var translated := _registration_compile("first", scope)
	assert_true(translated.ok)
	if not translated.ok: return
	assert_eq(translated.value.events[1].text, "TEST translated once.")
	_translation.add_message("Text/line.cache.one/text", "TEST translated again.")
	var refreshed := _registration_compile("first", scope)
	assert_true(refreshed.ok)
	if not refreshed.ok: return
	assert_eq(refreshed.value.events[1].text, "TEST translated again.")
	assert_eq(refreshed.value.content_sha256, translated.value.content_sha256)
	assert_ne(refreshed.value.program_sha256, translated.value.program_sha256,
		"unchanged physical bytes cannot authenticate an obsolete translation")

func test_separate_registration_validations_recheck_physical_bytes_and_keep_approved_hashes() -> void:
	var bundle: Dictionary = STRICT.parse_object(FileAccess.get_file_as_string(
		"res://tests/fixtures/dialogic/scene_reading_registration.json")).value
	var source := FileAccess.get_file_as_string("res://tests/fixtures/dialogic/scene_day_terminal.dtl")
	_write(source)
	for entry: Dictionary in bundle.entry_manifest.entries: entry.locators.en.path = PATH
	var original_bundle := bundle.duplicate(true)
	assert_true(MANIFEST.validate_scene_registration(bundle).ok,
		"all three shared-file entries must retain the checked-in programme and content hashes")
	assert_eq(bundle, original_bundle, "validation does not rewrite the caller's registration")
	_write(source + "\n# changed physical revision\n")
	var changed := MANIFEST.validate_scene_registration(bundle)
	assert_false(changed.ok, "a separate call must not reuse old physical content authentication")
	assert_eq(changed.get("message"), "programme hash", "changed bytes reach physical content authentication")
	_write(source)
	assert_true(MANIFEST.validate_scene_registration(bundle).ok, "restored bytes validate after a failed call")
	DirAccess.remove_absolute(PATH)
	var deleted := MANIFEST.validate_scene_registration(bundle)
	assert_false(deleted.ok, "a separate call cannot validate a deleted source")
	assert_eq(deleted.get("code"), &"scene_programme_unavailable", "deleted bytes reach the physical source check")

func test_all_shipped_entries_match_independent_cold_compilation_exactly() -> void:
	var bundle: Dictionary = STRICT.parse_object(FileAccess.get_file_as_string(
		"res://data/manifests/scene_story_registration.json")).value
	var entries: Array = bundle.entry_manifest.entries
	assert_eq(entries.size(), bundle.entry_manifest.entry_count, "this comparison covers the complete declared registration")
	var labels: Array = []
	var programmes := {}
	var paths := {}
	for row: Dictionary in bundle.scene_programme.entries: programmes[row.entry_id] = row
	for entry: Dictionary in entries:
		labels.append(entry.entry_id)
		paths[entry.locators.en.path] = true
	for path: String in paths: ADAPTER._scene_compile_cache.erase(path)

	var independent := {}
	for entry: Dictionary in entries:
		var row: Dictionary = programmes[entry.entry_id]
		var compiled: Dictionary = ADAPTER.compile_scene_programme(entry.locators.en.path,
			entry.entry_id, labels, row.markers)
		assert_true(compiled.ok, entry.entry_id + ": independent compilation")
		if compiled.ok:
			for index: int in compiled.value.nodes.size():
				var node: Dictionary = compiled.value.nodes[index]
				if node.kind == "caption": assert_eq(compiled.value.caption_nodes.get(node.line_id), index)
				if node.kind == "control": assert_eq(compiled.value.control_nodes.get(node.marker_id), index)
			assert_eq(compiled.value.content_sha256, row.content_sha256, entry.entry_id + ": registered content hash")
			assert_eq(compiled.value.program_sha256, row.program_sha256, entry.entry_id + ": registered programme hash")
		independent[entry.entry_id] = compiled
	# Discard compiled-result hits before the registration-local pass.
	for path: String in paths: ADAPTER._scene_compile_cache.erase(path)
	var scope := {}
	for entry: Dictionary in entries:
		var compiled: Dictionary = ADAPTER._compile_scene_programme_in_registration(
			entry.locators.en.path, entry.entry_id, labels, programmes[entry.entry_id].markers, scope)
		assert_eq(compiled, independent[entry.entry_id],
			entry.entry_id + ": exact events, graph, labels, native indices and hashes")
	for path: String in paths: ADAPTER._scene_compile_cache.erase(path)

func _install_reading_source() -> Dictionary:
	_scope = SCOPE.new()
	_scope.install(true)
	var bundle: Dictionary = STRICT.parse_object(FileAccess.get_file_as_string(READING.REGISTRATION)).value
	_write(FileAccess.get_file_as_string("res://tests/fixtures/dialogic/scene_day_terminal.dtl"))
	for entry: Dictionary in bundle.entry_manifest.entries: entry.locators.en.path = PATH
	assert_true(MANIFEST.configure_test_scene_registration(bundle).ok)
	return bundle

func test_prepared_configuration_shares_frozen_data_but_not_reading_progress() -> void:
	var bundle := _install_reading_source()
	var first := SESSION.new()
	var second := SESSION.new()
	assert_true(first.configure_scene().ok)
	assert_true(second.configure_scene().ok)
	for field: String in ["manifest", "catalogue", "registry", "_scene_bundle", "_caption_variants_by_line"]:
		assert_true(is_same(first.get(field), second.get(field)), field + " has one immutable owner")
		assert_true(first.get(field).is_read_only(), field)
	assert_true(SESSION._prepared_scene_configuration.is_read_only())
	for entry: Dictionary in first._scene_bundle.caption_registry.entries:
		assert_true(is_same(first.catalogue[entry.entry_id].lines, entry.lines))
	assert_true(first.catalogue[READING.A].is_read_only())
	assert_true(first.catalogue[READING.A].lines.is_read_only())
	assert_true(first.catalogue[READING.A].lines[0].is_read_only())
	assert_true(first.registry.beats.is_read_only())
	assert_true(first.registry.beats[0].presentation_signature.is_read_only())
	assert_true(first._caption_variants_by_line.values()[0].presentation_signature.is_read_only())
	assert_true(first._scene_programmes.is_empty(), "configuration does not compile unrelated passages")
	assert_true(second._scene_programmes.is_empty())
	assert_true(first.begin_scene(READING.TOKEN).ok)
	assert_true(second.begin_scene(READING.TOKEN).ok)
	assert_false(is_same(first.ledger, second.ledger))
	assert_true(is_same(first._scene_registration, second._scene_registration))
	assert_true(is_same(first.ledger._registered, second.ledger._registered))
	assert_same(first._caption_variants_by_line, first.ledger._by_line)
	for beat: Dictionary in first.registry.beats:
		assert_same(first.ledger._by_line[beat.line_id], beat)
	assert_true(is_same(first._fork_scene_configuration()._scene_registration, first._scene_registration))
	assert_true(READING.enter(first, READING.A, "test:first").ok)
	assert_true(READING.enter(second, READING.A, "test:second").ok)
	assert_false(is_same(first._scene_programmes, second._scene_programmes))
	assert_true(is_same(first._scene_programmes[READING.A].nodes, second._scene_programmes[READING.A].nodes))
	assert_true(first._scene_programmes[READING.A].nodes.is_read_only())
	assert_true(first._scene_programmes[READING.A].nodes[0].is_read_only())
	var retained := READING.checkpoint(second)
	assert_true(READING.advance_detached(first).ok)
	assert_eq(READING.checkpoint(second), retained, "advancing one session cannot advance the other")
	var labels: Array = []
	for entry: Dictionary in bundle.entry_manifest.entries: labels.append(entry.entry_id)
	var programme: Dictionary = bundle.scene_programme.entries.filter(
		func(row: Dictionary) -> bool: return row.entry_id == READING.A)[0]
	var compiled := ADAPTER.compile_scene_programme(PATH, programme.entry_id, labels, programme.markers)
	assert_true(compiled.ok)
	if not compiled.ok: return
	var pristine := compiled
	assert_true(compiled.value.nodes.is_read_only())
	assert_true(compiled.value.nodes[0].is_read_only())
	assert_eq(ADAPTER.compile_scene_programme(PATH, programme.entry_id, labels, programme.markers), pristine,
		"repeated queries return the same compiled programme")
	assert_eq(first._scene_programmes[programme.entry_id].nodes, pristine.value.nodes)
	assert_eq(second._scene_programmes[programme.entry_id].nodes, pristine.value.nodes)

func test_prepared_configuration_trusts_installed_process_but_strict_validation_reads_edits() -> void:
	var bundle := _install_reading_source()
	var original := FileAccess.get_file_as_string(PATH)
	assert_true(SESSION.new().configure_scene().ok)
	var prepared: Dictionary = SESSION._prepared_scene_configuration
	_write(original + "\n# changed source\n")
	assert_true(SESSION.new().configure_scene().ok, "prepared process content is immutable")
	assert_true(is_same(SESSION._prepared_scene_configuration, prepared))
	assert_false(MANIFEST.validate_scene_registration(bundle).ok,
		"the separate release validator must still detect changed physical content")

func test_prepared_configuration_bypasses_translation_enabled_compilation() -> void:
	var bundle := _install_reading_source()
	var canonical := SESSION.new()
	assert_true(canonical.configure_scene().ok)
	assert_true(canonical._ensure_scene_programme(READING.A).ok)
	ProjectSettings.set_setting("dialogic/translation/enabled", true)
	var translated := SESSION.new()
	assert_true(translated.configure_scene().ok)
	assert_true(translated._ensure_scene_programme(READING.A).ok)
	assert_false(is_same(canonical._scene_programmes[READING.A].nodes, translated._scene_programmes[READING.A].nodes), "translation mode recompiles independently")
	var line: Dictionary = bundle.caption_registry.entries[0].lines[0]
	_translation = Translation.new()
	_translation.set_locale("en")
	_translation.add_message("Text/%s/text" % line.line_id, "TEST changed translation.")
	TranslationServer.add_translation(_translation)
	TranslationServer.set_locale("en")
	var revised_translation := SESSION.new()
	assert_true(revised_translation.configure_scene().ok)
	assert_true(revised_translation._ensure_scene_programme(READING.A).ok, "runtime reads translated prose without re-proving the shipped hash")
	ProjectSettings.set_setting("dialogic/translation/enabled", false)
	var restored := SESSION.new()
	assert_true(restored.configure_scene().ok)
	assert_true(restored._ensure_scene_programme(READING.A).ok)
	assert_true(is_same(restored._scene_programmes[READING.A].nodes, canonical._scene_programmes[READING.A].nodes))

func test_prepared_configuration_follows_selected_registration_identity() -> void:
	var bundle := _install_reading_source()
	var first := SESSION.new()
	assert_true(first.configure_scene().ok)
	var inner := SCOPE.new()
	inner.install(true)
	assert_true(MANIFEST.configure_test_scene_registration(bundle).ok)
	var replacement := SESSION.new()
	assert_true(replacement.configure_scene().ok)
	assert_eq(first.fingerprint, replacement.fingerprint, "identical registered content has the same fingerprint")
	assert_true(is_same(first._scene_bundle, replacement._scene_bundle))
	assert_true(is_same(first._scene_registration, replacement._scene_registration))
	assert_false(is_same(first._scene_programmes, replacement._scene_programmes), "each session owns its populated programme map")
	inner.restore()
	var restored := SESSION.new()
	assert_true(restored.configure_scene().ok)
	assert_true(is_same(first._scene_bundle, restored._scene_bundle))
	assert_eq(first._scene_programmes, restored._scene_programmes)

func test_runtime_compiler_reuses_frozen_selected_mapping_without_rereading_source() -> void:
	var bundle := _install_reading_source()
	var labels: Array = []
	for entry: Dictionary in bundle.entry_manifest.entries: labels.append(entry.entry_id)
	var programme: Dictionary = bundle.scene_programme.entries[0]
	var first := ADAPTER.compile_runtime_scene_programme(PATH, programme.entry_id, programme.markers)
	assert_true(first.ok)
	if not first.ok: return
	assert_true(first.is_read_only())
	assert_true(first.value.nodes.is_read_only())
	var registered := ADAPTER._compile_scene_programme_in_registration(PATH, programme.entry_id, labels, programme.markers, {})
	assert_true(is_same(first, registered), "registration and playback share the frozen programme")
	_write("not the installed programme")
	var reused := ADAPTER.compile_runtime_scene_programme(PATH, programme.entry_id, programme.markers)
	assert_true(is_same(first, reused), "same process keeps its installed immutable programme")
	assert_false(ADAPTER.compile_scene_programme(PATH, programme.entry_id, labels, programme.markers).ok,
		"explicit artifact checking still reads physical input")

func test_runtime_preparation_shares_one_native_parse_for_entries_in_one_dtl() -> void:
	var bundle := _install_reading_source()
	var labels: Array = []
	for entry: Dictionary in bundle.entry_manifest.entries: labels.append(entry.entry_id)
	# Strict fixture selection warmed its result cache; production startup does not.
	ADAPTER._scene_compile_cache.erase(PATH)
	var parsed_sources := {}
	var first_index: Dictionary
	var first_events: Array
	for programme: Dictionary in bundle.scene_programme.entries:
		var compiled := ADAPTER.compile_runtime_scene_programme(PATH, programme.entry_id,
			programme.markers, parsed_sources)
		assert_true(compiled.ok)
		assert_eq(parsed_sources.size(), 1, "one physical DTL owns one invocation-local parse")
		if parsed_sources.is_empty(): return
		if first_index.is_empty():
			first_index = parsed_sources[PATH]
			first_events = first_index.source_events
		else:
			assert_true(is_same(first_index, parsed_sources[PATH]))
			assert_true(is_same(first_events, parsed_sources[PATH].source_events),
				"another entry must reuse the same indexed event sequence")
		assert_eq(compiled, ADAPTER.compile_scene_programme(PATH, programme.entry_id, labels, programme.markers),
			"shared parsing preserves the strict compiler's exact semantic and native mapping")
	assert_gt(bundle.scene_programme.entries.size(), 1, "fixture exercises several entries")
	assert_false(ADAPTER._scene_runtime_parsed_sources.has(PATH))
	assert_true(is_same(first_events, parsed_sources[PATH].source_events))
	parsed_sources.clear()
	var programme: Dictionary = bundle.scene_programme.entries[0]
	assert_true(ADAPTER.compile_runtime_scene_programme(PATH, programme.entry_id, programme.markers).ok,
		"cached semantic mappings remain valid after local native resources are released")

func test_lazy_parse_releases_only_after_the_last_successful_sibling() -> void:
	var bundle := _install_reading_source()
	ADAPTER._scene_compile_cache.erase(PATH)
	var programmes: Array = bundle.scene_programme.entries
	var compiled := {}
	for index in range(programmes.size() - 1):
		var row: Dictionary = programmes[index]
		var result := ADAPTER.compile_runtime_scene_programme(PATH, row.entry_id, row.markers)
		assert_true(result.ok)
		compiled[row.entry_id] = result
		assert_true(ADAPTER._scene_runtime_parsed_sources.has(PATH))
	var last: Dictionary = programmes.back()
	var invalid := ADAPTER.compile_runtime_scene_programme(PATH, last.entry_id, [{"label": "missing"}])
	assert_false(invalid.ok)
	assert_true(ADAPTER._scene_runtime_parsed_sources.has(PATH))
	var final := ADAPTER.compile_runtime_scene_programme(PATH, last.entry_id, last.markers)
	assert_true(final.ok)
	compiled[last.entry_id] = final
	assert_false(ADAPTER._scene_runtime_parsed_sources.has(PATH))
	for row: Dictionary in programmes:
		var reused := ADAPTER.compile_runtime_scene_programme(PATH, row.entry_id, row.markers)
		assert_true(is_same(reused, compiled[row.entry_id]))
	assert_false(ADAPTER._scene_runtime_parsed_sources.has(PATH))

func test_initial_checkpoint_reuses_runtime_compilation_and_keeps_exact_first_caption() -> void:
	var bundle := _install_reading_source()
	var bridge := preload("res://autoload/DialogicBridge.gd")
	var timing := preload("res://scripts/narrative/SceneValidationTiming.gd")
	var scene := {"registration_sha256": MANIFEST.scene_registration_fingerprint(),
		"active_occurrence_id": "TEST.initial.cache", "entry_id": READING.A,
		"notification": {}, "active_challenge": {}, "return_to": null}
	var previous := OS.get_environment("DWM_SCENE_VALIDATION_PROFILE")
	OS.set_environment("DWM_SCENE_VALIDATION_PROFILE", "1")
	var observed: bool = timing.begin_scope("initial_checkpoint_test", "fresh", "scene", 0)
	assert_true(observed)
	if not observed:
		OS.set_environment("DWM_SCENE_VALIDATION_PROFILE", previous)
		return
	var cold: Dictionary = bridge._build_current_scene_initial_checkpoint(scene, bundle)
	var cold_calls: int = timing._record.compilation_calls
	timing.end_scope(cold.get("ok", false))
	assert_true(timing.begin_scope("initial_checkpoint_test", "retained", "scene", 0))
	var warm: Dictionary = bridge._build_current_scene_initial_checkpoint(scene, bundle)
	var warm_calls: int = timing._record.compilation_calls
	timing.end_scope(warm.get("ok", false))
	OS.set_environment("DWM_SCENE_VALIDATION_PROFILE", previous)
	assert_true(cold.ok, str(cold))
	assert_true(warm.ok, str(warm))
	if not cold.ok or not warm.ok: return
	assert_eq(cold_calls, 1,
		"first target compiles once; session configuration leaves other passages lazy")
	assert_eq(warm_calls, 0, "retained New Account does not recompile installed entries")
	assert_eq(warm, cold, "cache reuse preserves the complete initial checkpoint")
	var labels: Array = []
	var markers: Array = []
	var target := {}
	for entry: Dictionary in bundle.entry_manifest.entries: labels.append(entry.entry_id)
	for programme: Dictionary in bundle.scene_programme.entries:
		if programme.entry_id == READING.A: markers = programme.markers
	for row: Dictionary in bundle.targets:
		if row.target.kind == "scene" and row.target.entry_id == READING.A: target = row.target
	var independent := ADAPTER.compile_scene_programme(PATH, READING.A, labels, markers)
	assert_true(independent.ok, str(independent))
	if independent.ok:
		var index: int = independent.value.label_nodes[target.label]
		assert_eq(cold.value.reading_session.frontier.line_id, independent.value.nodes[index].line_id,
			"opening caption still follows the authored target label")
	var retained := cold.duplicate(true)
	scene.active_occurrence_id = "TEST.initial.next"
	var next: Dictionary = bridge._build_current_scene_initial_checkpoint(scene, bundle)
	assert_true(next.ok, str(next))
	if next.ok:
		assert_eq(next.value.reading_session.frontier.line_id, cold.value.reading_session.frontier.line_id)
		assert_ne(next.value.transaction_id, cold.value.transaction_id)
	assert_eq(cold, retained, "a later account does not mutate prior reading state")

func test_scene_programmes_compile_only_when_admitted_or_restored() -> void:
	_install_reading_source()
	var first := SESSION.new()
	assert_true(first.configure_scene().ok)
	assert_true(first._scene_programmes.is_empty())
	assert_true(first.begin_scene(READING.TOKEN).ok)
	assert_true(READING.enter(first, READING.A, "test:lazy").ok)
	assert_eq(first._scene_programmes.keys(), [READING.A])
	assert_eq(ADAPTER._scene_runtime_programmes.keys(), [READING.A], "other passages remain uncompiled")
	var saved := READING.checkpoint(first)
	assert_true(saved.ok)
	if not saved.ok: return
	var restored := SESSION.new()
	assert_true(restored.configure_scene().ok)
	assert_true(restored.restore(saved.value.reading_session, READING.A).ok)
	assert_eq(restored._scene_programmes.keys(), [READING.A])
	assert_true(READING.advance_detached(restored).ok, "first input uses the restored passage")
	assert_eq(READING.frontier(first), saved.value.reading_session.frontier, "restore/advance cannot mutate source")
	var sibling: RefCounted = restored._fork_scene_configuration()
	assert_true(sibling._ensure_scene_programme(READING.B).ok)
	assert_false(restored._scene_programmes.has(READING.B), "fork preparation does not mutate the source session")
	assert_true(READING.enter(restored, READING.B, "test:lazy-next").ok)
	assert_true(restored._scene_programmes.has(READING.B), "later entry prepares when reached")
	assert_false(restored._scene_programmes.has(READING.CONTACT), "unopened Contacts stays lazy")

func test_lazy_runtime_entries_share_parse_until_registration_changes_and_bypass_translation() -> void:
	var bundle := _install_reading_source()
	# Force a cold runtime parse instead of the strict fixture-selection result.
	ADAPTER._scene_compile_cache.erase(PATH)
	var first: Dictionary = bundle.scene_programme.entries[0]
	var second: Dictionary = bundle.scene_programme.entries[1]
	assert_true(ADAPTER.compile_runtime_scene_programme(PATH, first.entry_id, first.markers).ok)
	assert_true(ADAPTER._scene_runtime_parsed_sources.has(PATH))
	if not ADAPTER._scene_runtime_parsed_sources.has(PATH): return
	var parsed: Dictionary = ADAPTER._scene_runtime_parsed_sources[PATH]
	assert_true(ADAPTER.compile_runtime_scene_programme(PATH, second.entry_id, second.markers).ok)
	assert_true(is_same(parsed, ADAPTER._scene_runtime_parsed_sources[PATH]),
		"separate lazy calls reuse the same day parse")
	ProjectSettings.set_setting("dialogic/translation/enabled", true)
	_translation = Translation.new()
	_translation.set_locale("en")
	var line: Dictionary = bundle.caption_registry.entries[0].lines[0]
	_translation.add_message("Text/%s/text" % line.line_id, "TEST newly translated lazy caption.")
	TranslationServer.add_translation(_translation)
	TranslationServer.set_locale("en")
	var local_parse := {}
	var translated := ADAPTER.compile_runtime_scene_programme(PATH, first.entry_id, first.markers, local_parse)
	assert_true(translated.ok)
	if translated.ok:
		assert_true(translated.value.events.any(func(event: Dictionary) -> bool:
			return event.get("text") == "TEST newly translated lazy caption."),
			"translation-enabled compilation cannot return stale canonical prose")
	assert_true(local_parse.is_empty(), "translation neither reads nor populates shared parse scopes")
	assert_true(is_same(parsed, ADAPTER._scene_runtime_parsed_sources[PATH]))
	assert_false(is_same(translated, ADAPTER._scene_runtime_programmes[first.entry_id]))
	ProjectSettings.set_setting("dialogic/translation/enabled", false)
	var inner := SCOPE.new()
	inner.install(true)
	assert_true(MANIFEST.configure_test_scene_registration(bundle).ok)
	ADAPTER._scene_compile_cache.erase(PATH)
	assert_true(ADAPTER.compile_runtime_scene_programme(PATH, first.entry_id, first.markers).ok)
	assert_true(is_same(parsed, ADAPTER._scene_runtime_parsed_sources[PATH]),
		"the same immutable registration retains its indexed parse")
	assert_true(ADAPTER._scene_runtime_programmes.has(first.entry_id))
	assert_true(ADAPTER._scene_runtime_programmes.has(second.entry_id))
	inner.restore()

func test_context_registry_shares_frozen_records() -> void:
	_install_reading_source()
	var context := preload("res://scripts/narrative/FrozenPresentationContext.gd")
	var selected := MANIFEST.scene_contract_tables()
	assert_true(selected.ok)
	var schema := context.schema_view(READING.A)
	assert_true(schema.ok)
	if not schema.ok: return
	var canonical: Dictionary = selected.bundle.context_registry.schemas.filter(
		func(row: Dictionary) -> bool: return row.entry_id == READING.A)[0]
	assert_true(is_same(context._schemas[READING.A], canonical))
	assert_true(is_same(context._ids, selected.bundle.ids_registry))
	assert_true(context._ids.is_read_only())
	assert_same(schema.value, canonical)
	assert_true(canonical.is_read_only())


func test_entry_targets_keep_all_roles_and_detached_bundle_order() -> void:
	var bundle := _install_reading_source()
	var tables: Dictionary = MANIFEST.scene_contract_tables().value
	var targets: Array = MANIFEST._scene_targets_by_entry[READING.A]
	assert_true(targets.is_read_only())
	assert_eq(targets, [tables.targets.return_a.target, tables.targets.target_a.target])
	assert_same(MANIFEST.scene_target(bundle, READING.A, "scene"), tables.targets.target_a.target)
	assert_same(MANIFEST.scene_target(bundle, READING.A, "return"), tables.targets.return_a.target)
	assert_true(MANIFEST.scene_target(bundle, READING.A, "contact").is_empty())
	assert_true(MANIFEST.scene_target(bundle, "missing", "scene").is_empty())
	var detached := bundle.duplicate(true)
	var replacement: Dictionary = tables.targets.target_a.target.merged({"label": "other"}, true)
	detached.targets.append({"target_id": "other", "target": replacement})
	assert_same(MANIFEST.scene_target(detached, READING.A, "scene"), replacement)
	assert_false(MANIFEST.has_scene_target(READING.A, replacement))
	assert_true(MANIFEST.has_scene_target(READING.A, tables.targets.return_a.target))


func test_scene_markers_use_only_the_selected_bundles_index() -> void:
	var bundle := _install_reading_source()
	for entry: Dictionary in bundle.scene_programme.entries:
		assert_same(MANIFEST.scene_markers(bundle, entry.entry_id), entry.markers)
	assert_true(MANIFEST.scene_markers(bundle, "missing").is_empty())
	var detached := bundle.duplicate(true)
	var replacement := [{"marker_id": "replacement"}]
	detached.scene_programme.entries.append({"entry_id": READING.A, "markers": replacement})
	assert_same(MANIFEST.scene_markers(detached, READING.A), replacement)
	assert_true(MANIFEST.scene_markers(detached, "missing").is_empty())
	assert_same(MANIFEST.scene_markers(bundle, READING.A), MANIFEST.scene_contract_tables().value.entries[READING.A].markers)


func test_callable_boundaries_follow_in_place_edits_and_return_to_cached_programme() -> void:
	_write(SHARED_SOURCE)
	var labels: Array = ["first", "second"]
	var first := ADAPTER.compile_scene_programme(PATH, "first", labels)
	assert_true(first.ok)
	if not first.ok: return
	assert_false(first.value.text_by_line.has("line.cache.two"))
	labels[1] = "other"
	var expanded := ADAPTER.compile_scene_programme(PATH, "first", labels)
	assert_true(expanded.ok)
	if not expanded.ok: return
	assert_true(expanded.value.text_by_line.has("line.cache.two"))
	labels[1] = "second"
	assert_same(ADAPTER.compile_scene_programme(PATH, "first", labels), first)
	labels.append(Vector2.ZERO)
	assert_false(ADAPTER.compile_scene_programme(PATH, "first", labels).ok)
	labels.pop_back()
	assert_same(ADAPTER.compile_scene_programme(PATH, "first", labels), first)
	labels[1] = &"second"
	assert_same(ADAPTER.compile_scene_programme(PATH, "first", labels), first)

func test_parser_maps_nonblank_source_lines_before_branch_and_continuation_expansion() -> void:
	for source: String in [
		"", "\n \t\r\n", SHARED_SOURCE, "\n  \nlabel first\r\n\t# note\r\nreturn\r\n",
		"if true:\n\tif true:\n\t\t\\Nested\n\n\\After\\\ncontinued\nreturn",
		"if true:\n\\Next\\\ncontinued\\\nlast\n", "\\End\\", "\\End\\\n\nreturn",
	]:
		var lines := source.split("\n")
		var native := DialogicTimeline.new()
		native.from_text(source)
		native.process()
		var expected := {}
		for line: int in native.text_lines_indexed:
			var index: int = native.text_lines_indexed[line]
			if line < lines.size() and not lines[line].strip_edges().is_empty() and not expected.has(index):
				expected[index] = line + 1
		var mapped := {}
		var parsed := ADAPTER._parse_scene_programme_source(source, mapped)
		assert_eq(parsed.text_lines_indexed, native.text_lines_indexed)
		assert_eq(parsed.indent_format, native.indent_format)
		assert_eq(mapped, expected)
		var indexed := ADAPTER._index_scene_programme_source(source)
		var projected := PackedInt32Array()
		var last := 1
		for index in native.events.size():
			last = expected.get(index, last)
			projected.append(last)
		assert_eq(indexed.event_lines, projected)

func test_compiler_index_keeps_source_lines_and_releases_redundant_caption_text() -> void:
	var text := "label sample\n\\One\\\ntwo #id:line.one\nreturn\n"
	var native := ADAPTER._parse_scene_programme_source(text)
	var indexed := ADAPTER._index_scene_programme_source(text)
	var compact := ADAPTER._parse_scene_programme_source(text, {}, false)
	assert_eq(indexed.event_lines, PackedInt32Array([1, 2, 4]))
	assert_eq(native.text_lines_indexed[2], 1)
	assert_true(compact.text_lines_indexed.is_empty())
	assert_eq(native.events[1].event_node_as_text, "\\One\\\ntwo #id:line.one")
	assert_eq(compact.events[1].event_node_as_text, "")
	assert_eq(compact.events[1].text, "One\ntwo")
	assert_eq(compact.events[1]._translation_id, "line.one")
	assert_eq(compact.events[2].event_node_as_text, "return")

	assert_eq(indexed.source_events.size(), native.events.size())
	assert_true(indexed.source_events[0] is DialogicLabelEvent)
	assert_true(indexed.source_events[2] is DialogicReturnEvent)
	assert_null(indexed.source_events[1])
	assert_eq(indexed.line_ids[1], "line.one")
	assert_eq(indexed.captions[1], "One\ntwo")

func test_compiler_caption_parser_isolates_ids_speakers_and_multiline_text() -> void:
	var source := "label first\n\\First #id:line.one\n\n\\Without ID\n\\Two\\\nlines #id:line.two\n\\{speaker}: Hello #id:line.three\n\\Last #id:line.four\nreturn\n"
	var indexed := ADAPTER._index_scene_programme_source(source)
	assert_eq(indexed.event_lines, PackedInt32Array([1, 2, 4, 5, 7, 8, 9]))
	assert_eq(indexed.line_ids, PackedStringArray(["", "line.one", "", "line.two", "", "line.four", ""]))
	assert_eq(indexed.captions, PackedStringArray(["", "First", "Without ID", "Two\nlines", "", "Last", ""]))
	var speaker: DialogicTextEvent = indexed.source_events[4]
	assert_not_null(speaker)
	if speaker != null:
		assert_eq(speaker.character_identifier, "{speaker}")
		assert_eq(speaker.text, "Hello")
		assert_eq(speaker._translation_id, "line.three")
	var native := ADAPTER._parse_scene_programme_source(source)
	assert_false(is_same(native.events[1], native.events[2]))
	assert_eq(native.events[1].text, "First")
	assert_eq(native.events[2]._translation_id, "")

func test_compiler_respects_custom_text_defaults_for_missing_ids() -> void:
	var loop := Engine.get_main_loop()
	var previous: Variant = loop.get_meta("dialogic_event_defaults", {})
	loop.set_meta("dialogic_event_defaults", {"Text": {"_translation_id": "default"}})
	var indexed := ADAPTER._index_scene_programme_source("\\First #id:one\n\\Next\n")
	loop.set_meta("dialogic_event_defaults", previous)
	assert_eq(indexed.line_ids, PackedStringArray(["one", "default"]))

func test_shared_compiler_comments_and_returns_keep_distinct_native_positions() -> void:
	var source := "label first\n# repeated\nreturn\nlabel second\n# repeated\n# different\nreturn\n"
	var indexed := ADAPTER._index_scene_programme_source(source)
	var events: Array = indexed.source_events
	assert_eq(events.size(), 7)
	assert_true(is_same(events[1], events[4]))
	assert_false(is_same(events[1], events[5]))
	assert_true(is_same(events[2], events[6]))
	assert_eq(indexed.event_lines, PackedInt32Array([1, 2, 3, 4, 5, 6, 7]))
	var first := ADAPTER._compile_scene_programme_timeline(indexed, "first", CALLABLES, [])
	var second := ADAPTER._compile_scene_programme_timeline(indexed, "second", CALLABLES, [])
	assert_true(first.ok)
	assert_true(second.ok)
	if first.ok and second.ok:
		assert_eq(first.value.native_indices, [2])
		assert_eq(second.value.native_indices, [6])
	var playback := ADAPTER._parse_scene_programme_source(source)
	assert_false(is_same(playback.events[1], playback.events[4]))
	assert_false(is_same(playback.events[2], playback.events[6]))

func test_compiler_keeps_dynamic_caption_events_and_rejects_speakers() -> void:
	var text := "label sample\n\\Hello #id:line.one\nreturn\n"
	ProjectSettings.set_setting("dialogic/translation/enabled", true)
	var translated := ADAPTER._index_scene_programme_source(text)
	assert_true(translated.source_events[1] is DialogicTextEvent)
	ProjectSettings.set_setting("dialogic/translation/enabled", false)
	var original := DialogicResourceUtil.event_cache
	var cache := DialogicResourceUtil.get_event_cache().duplicate()
	cache[-1] = CustomKey.new()
	DialogicResourceUtil.event_cache = cache
	var custom := ADAPTER._index_scene_programme_source(text)
	DialogicResourceUtil.event_cache = original
	assert_true(custom.source_events[1] is CustomKey)
	var result := ADAPTER._compile_scene_programme_timeline(custom, "sample", ["sample"], [])
	assert_true(result.ok)
	if result.ok: assert_eq(result.value.events[1].line_id, "custom")
	var speaker := ADAPTER._compile_scene_programme_source(text.replace("Hello", "Rose: Hello"), "sample", ["sample"], [])
	assert_eq(speaker, {"ok": false, "code": &"scene_text_invalid", "line": 2})

class CustomKey extends DialogicTextEvent:
	func get_property_translation_key(property_name: String) -> String:
		return "Text/custom/" + property_name

func test_compiled_line_ids_match_the_dialogic_translation_key() -> void:
	for event: DialogicTextEvent in [DialogicTextEvent.new(), CustomKey.new()]:
		for id: String in ["", "line.猫", "part/id", "/id", "id/", "a\\b", "id\\", "a: b", ".", ".."]:
			event._translation_id = id
			var parts := event.get_property_translation_key("text").split("/")
			var expected := parts[1] if parts.size() == 3 and parts[0] == "Text" and parts[2] == "text" else ""
			assert_eq(ADAPTER._authored_line_id(event), expected, id)

func test_event_encoding_matches_canonical_bytes_for_text_controls_and_cues() -> void:
	var writer := preload("res://scripts/validation/CanonicalJsonWriter.gd")
	for text: String in ["plain", "“Title” 🌹", "line\nnext", "\t\\\"", "a\u0001b", "\u000b"]:
		var events := [{"kind": "label", "label": "chapter"},
			{"kind": "text", "line_id": "line.1", "text": text},
			{"kind": "return"}]
		assert_eq(ADAPTER._encode_scene_events(events), writer.stringify(events))
		events.append({"kind": "audio", "cue": {"kind": "music", "id": "track", "fade_seconds": 0.25}})
		assert_eq(ADAPTER._encode_scene_events(events), writer.stringify(events))
		events[1].line_id = "id\u0002"
		assert_eq(ADAPTER._encode_scene_events(events), writer.stringify(events))
