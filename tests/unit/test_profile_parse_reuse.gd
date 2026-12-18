extends "res://addons/gut/test.gd"

const MANAGER := preload("res://autoload/ProfileManager.gd")
const SCHEMA := preload("res://scripts/profile/ProfileSchema.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const READER := preload("res://scripts/validation/StrictJson.gd")
const SIGNATURE := preload("res://scripts/domain/narrative/PresentationSignature.gd")

class CountingProfile extends "res://autoload/ProfileManager.gd":
	var validated_texts: Array[String] = []
	func _profile_text_validator(text: String) -> Dictionary:
		validated_texts.append(text)
		return super._profile_text_validator(text)

var _entries_before: Dictionary

func before_each() -> void:
	_entries_before = SIGNATURE._entries.duplicate(true)

func after_each() -> void:
	SIGNATURE._entries = _entries_before

func _text(profile: Dictionary) -> String:
	var encoded := WRITER.stringify(profile)
	assert_true(encoded.ok, str(encoded))
	return str(encoded.value)

func test_reopened_profile_can_stage_captions_independently_of_cached_json() -> void:
	var manager: Node = autofree(MANAGER.new())
	var profile := SCHEMA.make_defaults()
	var text := _text(profile)
	var storage := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"profile-parse-reuse", preload("res://tests/support/FakeFileOps.gd").new({
			"profile-parse-reuse/profile.json": text.to_utf8_buffer()}))
	var loaded: Dictionary = manager.initialize(storage)
	assert_true(loaded.ok, str(loaded))
	if not loaded.ok: return
	var checked: Dictionary = manager._profile_text_validator(text)
	assert_eq(checked, {"ok": true, "code": &"ok", "value": profile})
	var parsed: Dictionary = checked.value
	assert_same(loaded.value, manager.get_profile_snapshot())
	assert_true(loaded.value.visited_line_ids.is_read_only())
	assert_eq(typeof(parsed.preferences.audio.music_volume), TYPE_FLOAT)
	var beats: Array[Dictionary] = [preload("res://tests/support/DialogueLibraryFixture.gd").beat()]
	assert_true(manager.stage_caption_history(beats, "").ok)
	assert_true(manager.is_caption_variant_witnessed(beats[0]))
	assert_eq(loaded.value, profile)
	assert_eq(parsed, profile)
	assert_same(manager._profile_text_validator(text).value, parsed)

func test_atomic_write_reuses_admitted_output_and_revalidates_persisted_text() -> void:
	var manager: Node = autofree(CountingProfile.new())
	var profile := SCHEMA.make_defaults()
	var draw := preload("res://scripts/domain/relationship/PairDeckDraw.gd").prepare_scene_assignment({}, "run.first", "creation.first", 0)
	assert_true(draw.ok)
	profile.pair_deck_draws["run.first"] = draw.value
	var storage := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"profile-write-reuse", preload("res://tests/support/FakeFileOps.gd").new({
			"profile-write-reuse/profile.json": _text(profile).to_utf8_buffer()}))
	assert_true(manager.initialize(storage).ok)
	for volume: float in [0.25, 0.5]:
		var previous: String = storage.read_text("profile.json").value
		manager.validated_texts.clear()
		assert_true(manager.set_preference(&"preferences.audio.music_volume", volume).ok)
		var current: String = storage.read_text("profile.json").value
		assert_ne(current, previous)
		assert_eq(current, WRITER._emit(manager.get_profile_snapshot()).value)
		assert_eq(manager.validated_texts.count(previous), 1)
		assert_eq(manager.validated_texts.count(current), 0, "the canonical output is already schema-checked")
		for text: String in manager.validated_texts:
			assert_eq(manager.validated_texts.count(text), 1)
		var admitted: Dictionary = storage.reconcile("profile.json", manager._profile_text_validator)
		assert_true(admitted.ok)
		assert_eq(manager.validated_texts.count(current), 1)
		assert_eq(admitted.value, manager.get_profile_snapshot())
		assert_true(admitted.value.preferences.audio.is_read_only())
		assert_eq(manager.get_preference(&"preferences.audio.music_volume"), volume)

func test_changed_and_malformed_text_cannot_reuse_another_profile() -> void:
	var manager: Node = autofree(MANAGER.new())
	var profile := SCHEMA.make_defaults()
	var first := _text(profile)
	assert_true(manager._profile_text_validator(first).ok)
	profile.preferences.audio.music_volume = 0.25
	var changed := _text(profile)
	assert_eq(manager._profile_text_validator(changed).value, profile)
	for malformed: String in ["{", "[]", "{\"schema_version\":10,\"schema_version\":10}"]:
		var expected := READER.parse_object(malformed)
		assert_false(expected.ok)
		assert_eq(manager._profile_text_validator(malformed), expected)
		assert_eq(manager._profile_text_validator(malformed), expected)
	assert_eq(manager._profile_text_validator(changed).value, profile)
	assert_eq(manager._profile_text_validator(first).value, SCHEMA.make_defaults())

func test_oversized_valid_text_keeps_result_without_retaining_it() -> void:
	var manager: Node = autofree(MANAGER.new())
	var profile := SCHEMA.make_defaults()
	var small := _text(profile)
	assert_true(manager._profile_text_validator(small).ok)
	var oversized := small + " ".repeat(MANAGER._PROFILE_PARSE_MAX_BYTES)
	var result: Dictionary = manager._profile_text_validator(oversized)
	assert_true(result.ok, str(result))
	assert_eq(result.value, profile)
	assert_true(manager._profile_parsed_document.is_empty())
	assert_eq(manager._profile_parsed_text, "")
	assert_eq(manager._profile_text_validator(small).value, profile)

func test_same_text_revalidates_changed_presentation_registry() -> void:
	var manager: Node = autofree(MANAGER.new())
	var signature := {"schema_version": 1, "entry_id": "ending.alone.normal",
		"fields": {"ending_role": "core", "ending_form": "alone_normal"}}
	var admitted := SIGNATURE.validate(signature)
	assert_true(admitted.ok, str(admitted))
	if not admitted.ok: return
	var identity: String = admitted.value.signature_id
	var profile := SCHEMA.make_defaults()
	profile.reached_presentations[identity] = signature
	profile.reached_presentation_chronology.first_witnessed.append(identity)
	var text := _text(profile)
	assert_true(manager._profile_text_validator(text).ok)
	var row: Dictionary = SIGNATURE._entries[signature.entry_id].duplicate(true)
	SIGNATURE._entries[signature.entry_id].allowed_ending_forms = []
	var expected := SCHEMA.validate(READER.parse_object(text).value)
	assert_false(expected.ok)
	assert_eq(manager._profile_text_validator(text), expected,
		"syntax reuse must not retain prior schema admission")
	SIGNATURE._entries[signature.entry_id] = row
	assert_true(manager._profile_text_validator(text).ok)


func test_loaded_caption_witnesses_survive_preference_writes_until_history_changes() -> void:
	var fixture := preload("res://tests/support/DialogueLibraryFixture.gd")
	var beat := fixture.beat()
	var logical := SCHEMA.make_defaults()
	logical.visited_line_ids.append(beat.line_id)
	logical.witnessed_caption_variants[fixture.key(beat)] = beat
	var disk := preload("res://scripts/profile/ProfileFile.gd").encode(logical)
	var storage := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"compact", preload("res://tests/support/FakeFileOps.gd").new({"compact/profile.json": _text(disk.value).to_utf8_buffer()}))
	var manager: Node = autofree(MANAGER.new())
	assert_true(manager.initialize(storage).ok)
	var loaded: Dictionary = manager.get_profile_snapshot().witnessed_caption_variants
	for volume: float in [0.25, 0.5, 0.75]:
		assert_true(manager.set_preference(&"preferences.audio.music_volume", volume).ok)
	assert_same(manager._loaded_caption_witnesses, loaded)
	assert_not_same(manager._profile_parsed_document.expanded.witnessed_caption_variants, loaded)
	var current: Dictionary = manager.get_profile_snapshot()
	var missing_visit := current.merged({"visited_line_ids": []}, true)
	assert_false(manager.commit_prepared_profile(missing_visit).ok)
	var changed := current.duplicate(true)
	changed.witnessed_caption_variants[fixture.key(beat)].beat_id = "changed"
	assert_false(manager.commit_prepared_profile(changed).ok)
	var additions: Array[Dictionary] = [fixture.beat("new")]
	assert_true(manager.stage_caption_history(additions, "").ok)
	assert_null(manager._loaded_caption_witnesses)
	assert_true(manager.is_caption_variant_witnessed(fixture.beat("new")))
	var reopened: Node = autofree(MANAGER.new())
	assert_true(reopened.initialize(storage).ok)
	assert_eq(reopened.get_profile_snapshot(), current)
	assert_true(reopened.reset_visited_history().ok)
	assert_null(reopened._loaded_caption_witnesses)
	assert_true(reopened.get_profile_snapshot().witnessed_caption_variants.is_empty())


func test_settings_edits_reuse_only_identical_compact_history() -> void:
	var manager: Node = autofree(MANAGER.new())
	var profile := SCHEMA.make_defaults()
	for line: String in ["line.Day1.one", "line.Day1.two"]:
		var id := "beat." + line
		var beat := {"line_id": line, "owning_entry_id": "Day1", "beat_id": id,
			"presentation_signature": {"content_revision": "1", "variant_id": id}}
		profile.visited_line_ids.append(line)
		profile.witnessed_caption_variants[WRITER.sha256(beat)] = beat
	var disk: Dictionary = preload("res://scripts/profile/ProfileFile.gd").encode(profile).value
	var first: Dictionary = manager._profile_text_validator(_text(disk))
	assert_true(first.ok)
	assert_true(manager._profile_parsed_document.disk.visited_line_ids[0].is_read_only())
	assert_true(manager._profile_parsed_document.disk.witnessed_caption_variants.is_read_only())
	disk.preferences.audio.music_volume = 0.25
	var next: Dictionary = manager._profile_text_validator(_text(disk))
	assert_true(next.ok)
	assert_same(next.value.visited_line_ids, first.value.visited_line_ids)
	assert_same(next.value.witnessed_caption_variants, first.value.witnessed_caption_variants)
	assert_eq(next.value.preferences.audio.music_volume, 0.25)
	var invalid := disk.duplicate(true)
	invalid.preferences.audio.music_volume = -1.0
	assert_false(manager._profile_text_validator(_text(invalid)).ok)
	invalid = disk.duplicate(true)
	invalid.witnessed_caption_variants.sha256 = "0".repeat(64)
	assert_false(manager._profile_text_validator(_text(invalid)).ok)
	invalid = disk.duplicate(true)
	invalid.schema_version = 12
	assert_false(manager._profile_text_validator(_text(invalid)).ok)
	disk.visited_line_ids[0][1] = "two|one"
	var reordered: Dictionary = manager._profile_text_validator(_text(disk))
	assert_true(reordered.ok)
	assert_eq(reordered.value.visited_line_ids, ["line.Day1.two", "line.Day1.one"])
	assert_eq(first.value.visited_line_ids, ["line.Day1.one", "line.Day1.two"])


func test_committed_history_reuse_ends_when_a_new_variant_is_staged() -> void:
	var fixture := preload("res://tests/support/DialogueLibraryFixture.gd")
	var manager: Node = autofree(MANAGER.new())
	var storage := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"committed", preload("res://tests/support/FakeFileOps.gd").new())
	assert_true(manager.initialize(storage).ok)
	var beat := fixture.beat()
	beat.make_read_only()
	var first: Array[Dictionary] = [beat]
	assert_true(manager.stage_caption_history(first, "").ok)
	assert_true(manager.set_preference(&"preferences.audio.music_volume", 0.25).ok)
	var committed: Dictionary = manager.get_profile_snapshot()
	assert_same(manager._loaded_caption_witnesses, committed.witnessed_caption_variants)
	assert_true(beat.presentation_signature.is_read_only())
	assert_false(manager.commit_prepared_profile(committed.merged({"visited_line_ids": []}, true)).ok)
	var next: Array[Dictionary] = [fixture.beat("second")]
	assert_true(manager.stage_caption_history(next, "").ok)
	assert_null(manager._loaded_caption_witnesses)
	assert_eq(committed.witnessed_caption_variants.size(), 1)
	assert_true(manager.set_preference(&"preferences.audio.music_volume", 0.5).ok)
	var reopened: Node = autofree(MANAGER.new())
	assert_true(reopened.initialize(storage).ok)
	assert_eq(reopened.get_profile_snapshot(), manager.get_profile_snapshot())
	assert_eq(reopened.get_profile_snapshot().witnessed_caption_variants.size(), 2)

func test_packed_records_expand_once_without_sharing_mutable_fields() -> void:
	var schema := {"schema_version": 1, "fields": {"tier": "string"}}
	SIGNATURE._entries = SIGNATURE._packed_entries({"schemas": {"role": schema}, "entries": {
		"ending.alone.normal": {"entry_id": "ending.alone.normal"},
		"first": [1, "role"], "second": [2, "role"], "ending": [null, "role", "last", ["full"]]}})
	var first: Dictionary = SIGNATURE.entry_record_view("first").value
	assert_true(first.has("ending_id"))
	assert_null(first.ending_id)
	first.allowed_ending_forms.append("changed")
	first.presentation_signature_schema.fields.tier = "changed"
	assert_same(first, SIGNATURE.entry_record_view("first").value)
	var second: Dictionary = SIGNATURE.entry_record_view("second").value
	assert_eq(second.allowed_ending_forms, [])
	assert_eq(second.presentation_signature_schema.fields.tier, "string")
	var ending: Dictionary = SIGNATURE.entry_record_view("ending").value
	assert_eq(ending.ending_id, "last")
	assert_eq(ending.allowed_ending_forms, ["full"])
	assert_false(SIGNATURE.entry_record_view("unknown").ok)

func test_invalid_packed_entries_never_publish_an_incomplete_index() -> void:
	for invalid: Variant in [null, {}, {"entries": {}, "schemas": {}}, {"entries": [], "schemas": {}}]:
		assert_true(SIGNATURE._packed_entries(invalid).is_empty())
	for value: Variant in [null, {}, [], [1], [1, "absent"], [1, "role", "partial"]]:
		var index := {"schemas": {"role": {}}, "entries": {
			"ending.alone.normal": {"entry_id": "ending.alone.normal"},
			"first": [1, "role"], "invalid": value}}
		assert_true(SIGNATURE._packed_entries(index).is_empty())


func test_restore_rechecks_replaced_history_and_unrelated_fields_on_compact_profile() -> void:
	var fixture := preload("res://tests/support/DialogueLibraryFixture.gd")
	var beat := fixture.beat()
	var logical := SCHEMA.make_defaults()
	logical.visited_line_ids.append(beat.line_id)
	logical.witnessed_caption_variants[fixture.key(beat)] = beat
	var disk := preload("res://scripts/profile/ProfileFile.gd").encode(logical)
	var storage := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"restore-history", preload("res://tests/support/FakeFileOps.gd").new({
			"restore-history/profile.json": _text(disk.value).to_utf8_buffer()}))
	var manager: Node = autofree(MANAGER.new())
	assert_true(manager.initialize(storage).ok)
	var current: Dictionary = manager.get_profile_snapshot()
	var altered := current.duplicate(true)
	altered.witnessed_caption_variants[fixture.key(beat)].line_id = "changed"
	for candidate: Dictionary in [altered, current.merged({"visited_line_ids": []}, true),
			current.merged({"preferences": {}}, true)]:
		var rejected := SCHEMA.check(candidate)
		assert_false(rejected.ok)
		assert_eq(manager.prepare_profile_document(candidate), rejected)
		assert_eq(manager.apply_restore_silent({"profile": candidate}), rejected)
		assert_eq(manager.rollback_restore_silent({"profile": candidate}), rejected)
		assert_same(manager.get_profile_snapshot(), current)
	var backup: Dictionary = manager.capture_restore_state().value
	assert_true(manager.apply_restore_silent({"profile": current}).ok)
	assert_true(manager.validate_restore_ready().ok)
	assert_true(manager.rollback_restore_silent(backup).ok)
	assert_eq(manager.get_profile_snapshot(), logical)


func test_staging_freezes_children_inside_read_only_caption_signatures() -> void:
	var manager: Node = autofree(MANAGER.new())
	var storage := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"staged-history", preload("res://tests/support/FakeFileOps.gd").new())
	assert_true(manager.initialize(storage).ok)
	var beat := preload("res://tests/support/DialogueLibraryFixture.gd").beat()
	var tags := ["green"]
	beat.presentation_signature["tags"] = tags
	beat.presentation_signature.make_read_only()
	beat.make_read_only()
	var beats: Array[Dictionary] = [beat]
	var staged: Dictionary = manager.stage_caption_history(beats, "")
	assert_true(staged.ok, str(staged))
	var snapshot: Dictionary = manager.get_profile_snapshot()
	assert_true(tags.is_read_only())
	assert_true(manager.validate_restore_ready().ok)
	assert_true(manager.flush_reading_history().ok)
	var reopened: Node = autofree(MANAGER.new())
	assert_true(reopened.initialize(storage).ok)
	assert_eq(reopened.get_profile_snapshot(), snapshot)
