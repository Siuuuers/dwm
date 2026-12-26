extends GutTest
## Current Run9 documents use the existing semantic scene fixture.
const SCHEMA_PATH := "res://scripts/infrastructure/save/SaveDocumentSchema.gd"
const SCHEMA := preload("res://scripts/infrastructure/save/SaveDocumentSchema.gd")
const FIXTURE := preload("res://tests/support/SceneRunSaveFixture.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
var scope := preload("res://tests/support/SceneValidationScope.gd").new()
var fixture: RefCounted

func before_all() -> void:
	scope.install(true)
	fixture = FIXTURE.new()
	var setup: Dictionary = fixture.setup(get_tree())
	assert_true(setup.ok, str(setup))

func after_all() -> void:
	fixture.close()
	scope.restore()

func _schema_exists() -> bool:
	return ResourceLoader.exists(SCHEMA_PATH, "Script")

func _bundle(sequence: int = 2) -> Dictionary:
	var snapshot: Dictionary = fixture.snapshot.duplicate(true)
	snapshot.checkpoint_sequence = sequence
	snapshot.checkpoint_id = "%s:%d" % [snapshot.run_id, sequence]
	return {"checkpoint_kind": "safe_marker", "snapshot": snapshot}

func test_signed_registration_is_not_a_previous_story_digest() -> void:
	for sign_text: String in ["+", "-"]:
		var snapshot: Dictionary = fixture.snapshot.duplicate(true)
		var digest := sign_text + "0".repeat(63)
		snapshot.scene.registration_sha256 = digest
		snapshot.narrative_checkpoint.manifest_fingerprint = digest
		assert_eq(RunSnapshotSchema.normalize_scene_content(snapshot).code, &"reading_context_invalid")

func test_bundle_keys_accept_reordered_strings_and_reject_engine_names() -> void:
	var snapshot: Dictionary = _bundle().snapshot
	var reordered := {"snapshot": snapshot, "checkpoint_kind": "safe_marker"}
	assert_true(RunSnapshotSchema._scene_keys(reordered, SCHEMA.BUNDLE_KEYS))
	var checked := SCHEMA._validate_bundle(reordered, snapshot)
	assert_true(checked.ok)
	assert_true(is_same(checked.value.candidate, snapshot))
	for invalid in [
		{&"snapshot": snapshot, "checkpoint_kind": "safe_marker"},
		{"snapshot": snapshot, &"checkpoint_kind": "safe_marker"},
		{&"snapshot": snapshot, &"checkpoint_kind": "safe_marker"},
		{"snapshot": snapshot, "unexpected": "safe_marker"},
	]:
		assert_false(RunSnapshotSchema._scene_keys(invalid, SCHEMA.BUNDLE_KEYS))
		var refused := SCHEMA._validate_bundle(invalid, snapshot)
		assert_false(refused.ok)
		assert_eq(refused.code, &"invalid_bundle_shape")

func test_current_discriminators_round_trip_with_matching_scene_versions() -> void:
	for row: Array in [[&"slot", 1, &"manual"], [&"quick", null, &"quick"],
			[&"autosave", null, &"automatic"], [&"autosave", null, &"day_start"],
			[&"autosave", null, &"ending"], [&"autosave", null, &"pre_board"],
			[&"autosave", null, &"logout"]]:
		var built: Dictionary = SCHEMA.build(row[0], row[1], row[2], _bundle(), [])
		assert_true(built.ok, str(built))
		if not built.ok: return
		assert_eq(built.value.schema_version, 9)
		assert_eq(built.value.current_snapshot.snapshot.schema_version, 9)
		assert_eq(built.value.slot_id, row[1])
		assert_true(SCHEMA.validate(StrictJson.parse_object(JSON.stringify(built.value)).value).ok)

func test_build_normalizes_engine_text_and_shares_untouched_gameplay() -> void:
	var current := _bundle()
	current.snapshot.desktop.board.phase = &"NONE"
	var built: Dictionary = SCHEMA.build(&"quick", null, &"quick", current, [])
	assert_true(built.ok, str(built))
	if not built.ok: return
	assert_eq(typeof(built.value.current_snapshot.snapshot.schema_version), TYPE_INT)
	assert_eq(typeof(built.value.current_snapshot.snapshot.desktop.board.phase), TYPE_STRING)
	assert_eq(typeof(current.snapshot.desktop.board.phase), TYPE_STRING_NAME)
	assert_true(is_same(built.value.current_snapshot.snapshot.gameplay, current.snapshot.gameplay))
	assert_false(is_same(built.value.current_snapshot.snapshot.desktop.board, current.snapshot.desktop.board))

func test_owned_snapshot_build_matches_independent_document_validation() -> void:
	var current := _bundle()
	var checked: Dictionary = preload("res://scripts/domain/run/RunSnapshotSchema.gd").validate(current.snapshot)
	assert_true(checked.ok)
	if not checked.ok: return
	var source: Dictionary = current.snapshot
	current.snapshot = checked.value.candidate
	var full: Dictionary = SCHEMA.build(&"slot", 1, &"manual", current, [])
	var owned: Dictionary = SCHEMA.build(&"slot", 1, &"manual", current, [], {}, {}, current.snapshot)
	assert_true(full.ok and owned.ok)
	if not full.ok or not owned.ok: return
	var encoded: Dictionary = WRITER.stringify(owned.value)
	assert_true(encoded.ok)
	assert_eq(encoded.value, WRITER.stringify(full.value).value)
	assert_true(SCHEMA.validate(StrictJson.parse_object(encoded.value).value).ok)
	assert_true(is_same(owned.value.current_snapshot.snapshot, checked.value.candidate))
	assert_true(is_same(checked.value.candidate, source))
	assert_true(is_same(owned.value.current_snapshot.snapshot.gameplay, source.gameplay))

func test_scene_journal_shares_the_validated_snapshot_and_supports_outgoing_validation() -> void:
	var first := _bundle(2)
	var current := _bundle(3)
	var built: Dictionary = SCHEMA.build(&"autosave", null, &"automatic", current, [first])
	assert_true(built.ok, str(built))
	if not built.ok: return
	assert_true(SCHEMA.validate(built.value).ok)
	assert_true(SCHEMA.validate_outgoing(built.value, [first]).ok)
	assert_true(is_same(built.value.recovery_journal[0].snapshot, first.snapshot))

func test_build_normalizes_journal_names_and_whole_numbers_without_changing_the_source() -> void:
	var first := _bundle(2)
	first.checkpoint_kind = &"safe_marker"
	first.snapshot.checkpoint_sequence = 2.0
	var before := var_to_bytes(first)
	var built: Dictionary = SCHEMA.build(&"slot", 1, &"manual", _bundle(3), [first])
	assert_true(built.ok, str(built))
	if not built.ok: return
	var entry: Dictionary = built.value.recovery_journal[0]
	assert_eq(typeof(entry.checkpoint_kind), TYPE_STRING)
	assert_eq(typeof(entry.snapshot.checkpoint_sequence), TYPE_INT)
	assert_true(is_same(entry.snapshot.gameplay, first.snapshot.gameplay))
	assert_eq(var_to_bytes(first), before)
	first.snapshot.checkpoint_sequence = INF
	var rejected: Dictionary = SCHEMA.build(&"slot", 1, &"manual", _bundle(3), [first])
	assert_eq(rejected.code, &"invalid_recovery_journal")
	assert_eq(rejected.message, "non-finite number at $.recovery_journal[0].snapshot.checkpoint_sequence")

func test_integral_float_normalization_forks_only_changed_paths_and_preserves_float_array_types() -> void:
	var run := preload("res://scripts/domain/run/RunSnapshotSchema.gd")
	var decimals: Array[float] = [1.0, 2.5]
	var source := {"dirty": [decimals], "pristine": {"numbers": [1, 2.5]}}
	var result: Dictionary = run._normalize_integral_floats(source)
	assert_true(is_same(result.pristine, source.pristine))
	assert_true(is_same(run._normalize_integral_floats(result), result))
	assert_false(is_same(result.dirty, source.dirty))
	assert_eq(typeof(result.dirty[0][0]), TYPE_INT)
	assert_eq(typeof(result.dirty[0][1]), TYPE_FLOAT)
	assert_eq(typeof(decimals[0]), TYPE_FLOAT)

func test_integral_float_normalization_preserves_frozen_dictionary_input() -> void:
	var run := preload("res://scripts/domain/run/RunSnapshotSchema.gd")
	var values: Dictionary[String, float] = {"whole": -2.0, "fraction": 0.5, "limit": INF}
	values.make_read_only()
	var normalized: Dictionary = run._normalize_integral_floats(values)
	assert_eq(normalized.keys(), values.keys())
	assert_eq(typeof(normalized.whole), TYPE_INT)
	assert_eq(normalized.whole, -2)
	assert_eq(normalized.fraction, 0.5)
	assert_eq(normalized.limit, INF)
	assert_true(values.is_read_only())
	assert_eq(typeof(values.whole), TYPE_FLOAT)
	assert_true(is_same(run._normalize_integral_floats(normalized), normalized))

func test_normalize_engine_text_returns_stringname_free_subtrees_by_identity() -> void:
	# A3: _normalize_engine_text rebuilds the whole current bundle AND the whole recovery journal on
	# every build, even though a StringName is rare and the rebuild is the identity in that case.
	# Making it identity-preserving is observable exactly where it pays: an unchanged subtree comes
	# back as the same container, and a tree that does contain a StringName rebuilds only the path
	# to it while its untouched siblings are returned by identity.
	assert_true(_schema_exists(), "SaveDocumentSchema must exist")
	if not _schema_exists():
		return
	var schema: Script = load(SCHEMA_PATH)

	var clean := {"outer": {"inner": [1, "two", 3.5, null, true]}, "empty": []}
	var clean_result: Variant = schema._normalize_engine_text(clean)
	assert_true(is_same(clean_result, clean), "a StringName-free tree is returned by identity")
	assert_true(is_same(clean_result["outer"], clean["outer"]), "...and so is every nested Dictionary")
	assert_true(is_same(clean_result["outer"]["inner"], clean["outer"]["inner"]),
		"...and every nested Array, at depth")

	var mixed := {"dirty": {"phase": &"NONE"}, "clean": {"kept": [1, 2]}}
	var mixed_result: Variant = schema._normalize_engine_text(mixed)
	assert_false(is_same(mixed_result, mixed), "a tree that contains a StringName is rebuilt")
	assert_false(is_same(mixed_result["dirty"], mixed["dirty"]), "the path to the StringName is rebuilt")
	assert_true(is_same(mixed_result["clean"], mixed["clean"]),
		"an untouched sibling container is returned by identity")
	assert_eq(typeof(mixed_result["dirty"]["phase"]), TYPE_STRING, "the StringName became a String")
	assert_eq(str(mixed_result["dirty"]["phase"]), "NONE", "with its text preserved")
	assert_eq(typeof(mixed["dirty"]["phase"]), TYPE_STRING_NAME, "the source is never mutated")

	# Conversion itself is unchanged: StringName keys, Array elements and bare values all convert.
	var keyed := {&"key": [&"element", {&"deep": &"value"}]}
	var keyed_result: Variant = schema._normalize_engine_text(keyed)
	var keyed_keys: Array = (keyed_result as Dictionary).keys()
	assert_eq(keyed_keys.size(), 1, "the key set is preserved")
	assert_eq(typeof(keyed_keys[0]), TYPE_STRING, "a StringName key becomes a String key")
	assert_eq(str(keyed_keys[0]), "key", "with its text preserved")
	assert_eq(typeof(keyed_result["key"][0]), TYPE_STRING, "an Array element converts")
	assert_eq(str(keyed_result["key"][0]), "element", "with its text preserved")
	assert_eq(typeof(keyed_result["key"][1]["deep"]), TYPE_STRING, "a nested value converts")
	var bare: Variant = schema._normalize_engine_text(&"bare")
	assert_eq(typeof(bare), TYPE_STRING, "a bare StringName converts")
	assert_eq(str(bare), "bare", "with its text preserved")
	var number: Variant = schema._normalize_engine_text(2.5)
	assert_eq(typeof(number), TYPE_FLOAT, "non-text leaves are untouched")
	assert_eq(number, 2.5, "and keep their value")

func test_invalid_primitive_reports_first_failure_at_its_original_path() -> void:
	var schema := preload("res://scripts/domain/run/RunSnapshotSchema.gd")
	for row: Array in [
		[{"history": [null, {"amount": INF}], "later": Vector2.ZERO}, "non-finite number at save.history[1].amount"],
		[[{7: true}], "non-string key at save[0]"],
		[{&"name": 1}, "non-string key at save"],
		[Vector2.ZERO, "unsupported type at save"],
	]:
		assert_eq(schema.validate_primitive_tree(row[0], "save"),
			{"ok": false, "code": &"invalid_primitive", "message": row[1]})

func test_primitive_tree_checks_typed_and_nested_values_in_insertion_order() -> void:
	var schema := preload("res://scripts/domain/run/RunSnapshotSchema.gd")
	var names: Array[StringName] = [&"invalid"]
	var readings: Array[float] = [1.5, NAN]
	var counts: Array[int] = [0, -1]
	var flags: Array[bool] = [true, false]
	var labels: Array[String] = ["", "合計"]
	var valid := [null, counts, flags, labels, -0.25, {"nested": [false]}]
	assert_true(schema.validate_primitive_tree(valid).ok)
	var input := {"before": valid, "readings": readings, "later": names}
	assert_eq(schema.validate_primitive_tree(input).message, "non-finite number at $.readings[1]")
	readings[1] = 0.0
	assert_eq(schema.validate_primitive_tree(input).message, "unsupported type at $.later[0]")
	input.later = [{"key": PackedInt32Array([1])}]
	assert_eq(schema.validate_primitive_tree(input).message, "unsupported type at $.later[0].key")


func test_frozen_recovery_snapshots_preserve_distinct_checkpoints_and_canonical_bytes() -> void:
	var earlier := [_bundle(2), _bundle(3), _bundle(4), _bundle(5)]
	var built := SCHEMA.build(&"slot", 1, &"manual", _bundle(6), earlier)
	assert_true(built.ok)
	if not built.ok: return
	var text: String = WRITER.stringify(built.value).value
	var parsed := StrictJson.parse_object(text, true)
	assert_true(parsed.ok)
	if not parsed.ok: return
	assert_true(SCHEMA.validate(parsed.value).ok)
	assert_eq(WRITER.stringify(parsed.value).value, text)
	for i in earlier.size():
		var saved: Dictionary = parsed.value.recovery_journal[i].snapshot
		assert_eq(saved.checkpoint_id, earlier[i].snapshot.checkpoint_id)
		assert_eq(saved.checkpoint_sequence, i + 2)
