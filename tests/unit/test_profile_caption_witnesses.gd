extends "res://addons/gut/test.gd"

const ARCHIVE := preload("res://tests/support/ArchivedProfile.gd")
const LEDGER := preload("res://scripts/profile/CaptionWitnessLedger.gd")
const SCHEMA := preload("res://scripts/profile/ProfileSchema.gd")
const MANAGER := preload("res://autoload/ProfileManager.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const OPS := preload("res://tests/support/FakeFileOps.gd")
const GATE := preload("res://tests/support/FakeApplicationMutationGate.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const STORE_ROOT := "caption-witness-profile"

class CountingStorage extends "res://scripts/infrastructure/storage/JsonFileStorage.gd":
	var writes := 0
	var failure: Dictionary = {}
	func _init(file_ops: RefCounted) -> void:
		super("caption-witness-profile", file_ops)
	func write_atomic(path: String, text: String, validator: Callable, keep_backup: bool = true) -> Dictionary:
		writes += 1
		if not failure.is_empty(): return failure.duplicate(true)
		return super.write_atomic(path, text, validator, keep_backup)

func _beat(variant: String = "a", revision: String = "fixture-r1") -> Dictionary:
	return {"beat_id": "fixture.caption", "line_id": "fixture.caption.line",
		"owning_entry_id": "fixture.caption.entry", "presentation_signature": {
			"content_revision": revision, "variant_id": variant, "tone": "sweet"}}

func _key(beat: Dictionary) -> String:
	var id := LEDGER.witness_id(beat)
	assert_false(id.is_empty(), str(beat))
	return id

func _manager(storage: RefCounted) -> Node:
	var manager := MANAGER.new()
	autofree(manager)
	var initialized: Dictionary = manager.initialize(storage)
	assert_true(initialized.get("ok", false), str(initialized))
	return manager

func _fixture(seed: Dictionary = {}) -> Dictionary:
	var ops := OPS.new(seed)
	var storage := CountingStorage.new(ops)
	return {"ops": ops, "storage": storage, "manager": _manager(storage)}

func test_revision_one_witness_matches_canonical_json_for_each_identifier() -> void:
	for field: String in ["beat_id", "line_id", "owning_entry_id"]:
		for suffix: String in ["-A_12", " %s/100%", 'a"b', "a\\b", "a\nb", "句", "😀"]:
			var beat := _beat()
			beat[field] += suffix
			beat.presentation_signature = {"variant_id": beat.beat_id, "content_revision": "1"}
			assert_eq(_key(beat), WRITER.sha256(beat), field + suffix)
			beat.presentation_signature.variant_id = "different"
			assert_eq(_key(beat), WRITER.sha256(beat), "Retain alternate variant identity")

func test_exact_descriptor_and_canonical_order_define_membership_without_occurrence_ids() -> void:
	var f := _fixture()
	var beat := _beat()
	var before: Dictionary = f.manager.get_profile_snapshot()
	assert_false(f.manager.is_caption_variant_witnessed(beat))
	assert_eq(f.manager.get_profile_snapshot(), before, "membership is a pure query")
	assert_true(f.manager.mark_caption_variant_witnessed(beat).ok)
	assert_true(f.manager.is_line_visited(beat.line_id), "one commit retains base-line compatibility")
	assert_false(f.manager.is_caption_variant_witnessed(_beat("b")), "same base line does not prove another variant")
	assert_false(f.manager.is_caption_variant_witnessed(_beat("a", "fixture-r2")), "revised content is unseen")
	var reordered := {"presentation_signature": {"tone": "sweet", "variant_id": "a", "content_revision": "fixture-r1"},
		"owning_entry_id": beat.owning_entry_id, "line_id": beat.line_id, "beat_id": beat.beat_id}
	assert_eq(_key(reordered), _key(beat))
	assert_true(f.manager.is_caption_variant_witnessed(reordered), "object insertion order is not a variant")
	for field: String in ["run_id", "attempt_id", "publication_id"]:
		var occurrence := beat.duplicate(true)
		occurrence[field] = "causal-only"
		assert_true(LEDGER.witness_id(occurrence).is_empty(), "occurrence fields cannot enter the semantic descriptor")


func test_standard_witness_ids_match_the_canonical_writer_for_saved_identifiers() -> void:
	for id: String in ["line.01", "第七日", "a\"b\\c", "left\nright", "left" + String.chr(1) + "right"]:
		var beat := {"presentation_signature": {"variant_id": id, "content_revision": "1"},
			"owning_entry_id": "entry." + id, "line_id": "line." + id, "beat_id": id}
		assert_eq(_key(beat), WRITER.sha256(beat))
		beat.presentation_signature["extra"] = [id, true]
		assert_eq(_key(beat), WRITER.sha256(beat))
	var invalid := _beat()
	invalid.presentation_signature = {"content_revision": "1", "variant_id": StringName(invalid.beat_id)}
	assert_true(LEDGER.witness_id(invalid).is_empty())

func test_invalid_caption_cannot_match_an_empty_id() -> void:
	var ledger := {"": {}}
	assert_false(LEDGER.new().contains(ledger, {}))
	assert_eq(LEDGER.validate(ledger), {"ok": false, "code": &"invalid_caption_witness_ledger", "path": "witnessed_caption_variants"})


func test_non_string_signature_fields_keep_their_canonical_identity() -> void:
	var beat := _beat()
	for signature in [{"content_revision": 1, "variant_id": beat.beat_id}, {"content_revision": "1", "variant_id": [beat.beat_id]}]:
		beat.presentation_signature = signature
		var id := WRITER.sha256(beat)
		assert_eq(_key(beat), id)
		assert_true(LEDGER.new().contains({id: beat}, beat))
		assert_true(LEDGER.validate({id: beat}).ok)


func test_mark_is_durable_read_only_and_duplicate_is_write_and_signal_free() -> void:
	var f := _fixture()
	var beat := _beat()
	watch_signals(f.manager)
	var writes: int = f.storage.writes
	assert_true(f.manager.mark_caption_variant_witnessed(beat).ok)
	assert_eq(f.storage.writes, writes + 1)
	assert_signal_emit_count(f.manager, "visited_history_changed", 1)
	assert_signal_emit_count(f.manager, "caption_variant_witness_changed", 1)
	var saved: Dictionary = f.manager.get_profile_snapshot()
	var revision: int = f.manager.get_profile_revision()
	assert_true(f.manager.mark_caption_variant_witnessed(beat).unchanged)
	assert_eq(f.storage.writes, writes + 1)
	assert_eq(f.manager.get_profile_revision(), revision)
	assert_signal_emit_count(f.manager, "caption_variant_witness_changed", 1)
	assert_true(beat.presentation_signature.is_read_only())
	assert_same(saved.witnessed_caption_variants[_key(beat)], beat)
	var restarted := _manager(STORAGE.new(STORE_ROOT, OPS.new(f.ops.snapshot_persisted())))
	assert_eq(restarted.get_profile_snapshot(), saved)
	assert_true(restarted.is_caption_variant_witnessed(_beat()))

func test_compact_profile_keeps_exact_witnesses_across_a_preference_commit() -> void:
	var f := _fixture()
	var beat := _beat()
	assert_true(f.manager.mark_caption_variant_witnessed(beat).ok)
	var reopened := _fixture(f.ops.snapshot_persisted())
	var profile: Dictionary = reopened.manager.get_profile_snapshot()
	var ledger: Dictionary = profile.witnessed_caption_variants
	assert_true(ledger[_key(beat)].presentation_signature.is_read_only())
	var prepared: Dictionary = reopened.manager.prepare_preferences({&"preferences.audio.music_volume": 0.25})
	assert_true(prepared.ok)
	assert_same(prepared.value.witnessed_caption_variants, ledger)
	assert_true(reopened.manager.commit_prepared_profile(prepared.value).ok)
	assert_true(reopened.manager.is_caption_variant_witnessed(beat))
	assert_eq(reopened.manager.get_preference(&"preferences.audio.music_volume"), 0.25)

	var changed: Dictionary = prepared.value.duplicate()
	changed.visited_line_ids = []
	assert_false(reopened.manager.commit_prepared_profile(changed).ok, "the shared witness still requires a base-line visit")
	changed.visited_line_ids = profile.visited_line_ids
	changed.witnessed_caption_variants = {_key(beat): _beat("b")}
	changed.witnessed_caption_variants.make_read_only()
	assert_eq(reopened.manager.commit_prepared_profile(changed).code, &"invalid_caption_witness_ledger")


func test_second_variant_publishes_exact_change_after_atomic_profile_adoption() -> void:
	var f := _fixture()
	assert_true(f.manager.mark_caption_variant_witnessed(_beat()).ok)
	var signals: Array = []
	f.manager.caption_variant_witness_changed.connect(func(id: String, witnessed: bool) -> void:
		signals.append({"id": id, "witnessed": witnessed, "profile": f.manager.get_profile_snapshot(),
			"disk": f.ops.snapshot_persisted()}))
	watch_signals(f.manager)
	var b := _beat("b")
	assert_true(f.manager.mark_caption_variant_witnessed(b).ok)
	assert_eq(signals.size(), 1)
	assert_eq(signals[0].id, _key(b))
	assert_true(signals[0].witnessed)
	assert_eq(signals[0].profile, f.manager.get_profile_snapshot())
	assert_eq(signals[0].disk, f.ops.snapshot_persisted())
	assert_signal_emit_count(f.manager, "visited_history_changed", 0, "the base line did not change")
	assert_eq(f.manager.get_profile_snapshot().visited_line_ids, [b.line_id])
	assert_eq(f.manager.get_profile_snapshot().witnessed_caption_variants.size(), 2)

func test_descriptor_refusals_do_not_write_even_after_base_line_visit() -> void:
	var f := _fixture()
	assert_true(ARCHIVE.visited_line(f.manager, _beat().line_id).ok)
	assert_false(f.manager.is_caption_variant_witnessed(_beat()))
	var before: Dictionary = f.manager.get_profile_snapshot()
	var writes: int = f.storage.writes
	assert_false(f.manager.mark_caption_variant_witnessed({}).ok)
	var integer := _beat()
	integer.presentation_signature.number = 1
	var floating := integer.duplicate(true)
	floating.presentation_signature.number = 1.0
	assert_false(f.manager.mark_caption_variant_witnessed(floating).ok,
		"floating-point values are outside the caption signature schema")
	assert_eq(f.storage.writes, writes)
	assert_eq(f.manager.get_profile_snapshot(), before)

func test_schema_checks_keys_descriptors_and_base_line_consistency() -> void:
	var profile := SCHEMA.make_defaults()
	var beat := _beat()
	profile.visited_line_ids = [beat.line_id]
	profile.witnessed_caption_variants[_key(beat)] = beat
	assert_true(SCHEMA.validate(profile).ok)
	for malformed: Variant in [null, [], {"wrong-hash": beat}, {_key(beat): _beat("b")}, {_key(beat): {}}]:
		var candidate := profile.duplicate(true)
		candidate.witnessed_caption_variants = malformed
		assert_false(SCHEMA.validate(candidate).ok)
	var missing_base := profile.duplicate(true)
	missing_base.visited_line_ids = []
	assert_false(SCHEMA.validate(missing_base).ok)
	var missing_field := profile.duplicate(true)
	missing_field.erase("witnessed_caption_variants")
	assert_false(SCHEMA.validate(missing_field).ok, "v10 never silently fills a missing exact ledger")


func test_generic_commits_and_restore_cannot_erase_exact_history() -> void:
	var f := _fixture()
	assert_true(f.manager.mark_caption_variant_witnessed(_beat()).ok)
	var older: Dictionary = f.manager.get_profile_snapshot()
	assert_true(f.manager.mark_caption_variant_witnessed(_beat("b")).ok)
	var before: Dictionary = f.manager.get_profile_snapshot()
	var writes: int = f.storage.writes
	assert_true(SCHEMA.validate(older).ok)
	assert_eq(f.manager.commit_prepared_profile(older).get("code"), &"caption_witness_rewind")
	assert_eq(f.manager.apply_restore_silent({"profile": older}).get("code"), &"caption_witness_rewind")
	assert_eq(f.storage.writes, writes)
	assert_eq(f.manager.get_profile_snapshot(), before)
	assert_true(f.manager.apply_restore_silent({"profile": before}).ok)
	assert_true(f.manager.rollback_restore_silent({"profile": before}).ok, "compensation retains its exact captured Profile")
	assert_eq(f.manager.get_profile_snapshot(), before)

func test_visit_lookup_follows_restores_staged_variants_and_resets() -> void:
	var f := _fixture()
	var manager: Node = f.manager
	var original: Dictionary = manager.get_profile_snapshot().duplicate(true)
	original.visited_line_ids = ["old", "alpha"]
	assert_true(manager.apply_restore_silent({"profile": original}).ok)
	assert_true(manager.is_line_visited("old"))
	var replacement := original.duplicate(true)
	replacement.visited_line_ids = ["new", "zulu"]
	assert_true(manager.apply_restore_silent({"profile": replacement}).ok)
	assert_false(manager.is_line_visited("old"))
	assert_true(manager.is_line_visited("new"))
	assert_true(manager.rollback_restore_silent({}).ok)
	assert_true(manager.is_line_visited("old"))
	assert_false(manager.is_line_visited("new"))
	var before: Dictionary = manager.get_profile_snapshot()
	var beats: Array[Dictionary] = [_beat(), _beat("b")]
	watch_signals(manager)
	assert_true(manager.stage_caption_history(beats, "").ok)
	assert_true(manager.is_line_visited(beats[0].line_id))
	assert_eq(manager.get_profile_snapshot().visited_line_ids, ["old", "alpha", beats[0].line_id])
	assert_true(manager.is_line_visited("alpha"))
	assert_true(manager.is_line_visited("old"))
	assert_eq(before.visited_line_ids, ["old", "alpha"])
	assert_signal_emit_count(manager, "visited_history_changed", 1)
	assert_true(manager.reset_visited_history().ok)
	assert_false(manager.is_line_visited("old"))
	assert_false(manager.is_line_visited(beats[0].line_id))

func test_only_visited_or_entire_reset_clears_exact_history() -> void:
	var f := _fixture()
	assert_true(f.manager.mark_caption_variant_witnessed(_beat()).ok)
	for method: String in ["reset_preferences", "reset_controls", "reset_gallery"]:
		assert_true(f.manager.call(method).ok)
		assert_true(f.manager.is_caption_variant_witnessed(_beat()), method)
	var stale: int = f.manager.get_profile_revision()
	assert_true(f.manager.mark_caption_variant_witnessed(_beat("b")).ok)
	assert_false(f.manager.reset_visited_history(stale).ok)
	watch_signals(f.manager)
	assert_true(f.manager.reset_visited_history(f.manager.get_profile_revision()).ok)
	assert_eq(f.manager.get_profile_snapshot().witnessed_caption_variants, {})
	assert_eq(f.manager.get_profile_snapshot().visited_line_ids, [])
	assert_signal_emit_count(f.manager, "caption_variant_witness_changed", 2)
	assert_true(f.manager.mark_caption_variant_witnessed(_beat()).ok)
	assert_true(f.manager.reset_entire_profile().ok)
	assert_false(f.manager.is_caption_variant_witnessed(_beat()))

func test_duplicate_mark_still_obeys_mutation_custody_and_fatal_latch() -> void:
	var f := _fixture()
	assert_true(f.manager.mark_caption_variant_witnessed(_beat()).ok)
	var gate := GATE.new()
	assert_true(f.manager.configure_mutation_gate(gate).ok)
	var held: Dictionary = gate.acquire(&"restore")
	assert_true(held.ok)
	var writes: int = f.storage.writes
	assert_eq(f.manager.mark_caption_variant_witnessed(_beat()).get("code"), &"MUTATION_ACTIVE")
	assert_eq(f.storage.writes, writes)
	assert_true(gate.release(&"restore", held.value.token).ok)
	f.storage.failure = {"ok": false, "code": &"indeterminate_commit", "fatal": true}
	assert_eq(f.manager.mark_caption_variant_witnessed(_beat("b")).get("code"), &"indeterminate_commit")
	f.storage.failure.clear()
	writes = f.storage.writes
	assert_eq(f.manager.set_preference(&"preferences.audio.music_volume", 0.8).code, &"indeterminate_commit")
	assert_eq(f.manager.mark_caption_variant_witnessed(_beat()).get("code"), &"indeterminate_commit")
	assert_eq(f.manager.mark_caption_variant_witnessed(_beat("b")).get("code"), &"indeterminate_commit")
	assert_eq(f.storage.writes, writes)
	assert_false(f.manager.is_caption_variant_witnessed(_beat("b")))

func test_real_atomic_file_failures_recover_one_coherent_profile_and_allow_retry() -> void:
	var initial := WRITER.stringify(SCHEMA.make_defaults())
	assert_true(initial.ok)
	var seed := {STORE_ROOT + "/profile.json": initial.value}
	var baseline := _fixture(seed)
	var start: int = baseline.ops.operation_count()
	assert_true(baseline.manager.mark_caption_variant_witnessed(_beat()).ok)
	var operations: int = baseline.ops.operation_count() - start
	assert_gt(operations, 0)
	var recovered_failures := 0
	for offset: int in range(1, operations + 1):
		var f := _fixture(seed)
		var before: Dictionary = f.manager.get_profile_snapshot()
		watch_signals(f.manager)
		f.ops.fail_after(f.ops.operation_count() + offset)
		var result: Dictionary = f.manager.mark_caption_variant_witnessed(_beat())
		if not result.ok:
			recovered_failures += 1
			assert_eq(f.manager.get_profile_snapshot(), before, "failed mutation has no live adoption")
			assert_signal_emit_count(f.manager, "caption_variant_witness_changed", 0)
			if not result.get("fatal", false):
				assert_true(f.manager.mark_caption_variant_witnessed(_beat()).ok,
					"consumed single FileOps fault permits exact live retry")
		var restarted := _manager(STORAGE.new(STORE_ROOT, OPS.new(f.ops.snapshot_persisted())))
		assert_true(SCHEMA.validate(restarted.get_profile_snapshot()).ok)
		assert_eq(restarted.is_caption_variant_witnessed(_beat()), restarted.is_line_visited(_beat().line_id),
			"restart cannot split the exact witness and its base visit")
		if result.ok: assert_true(restarted.is_caption_variant_witnessed(_beat()))
		assert_true(restarted.mark_caption_variant_witnessed(_beat()).ok)
		assert_true(restarted.is_caption_variant_witnessed(_beat()))
	assert_gt(recovered_failures, 0, "the sweep must actually exercise refused persistence")


func test_live_caption_history_stays_in_memory_until_one_flush() -> void:
	var library := preload("res://tests/support/DialogueLibraryFixture.gd")
	assert_true(library.install().ok)
	var f := _fixture()
	watch_signals(f.manager)
	var writes: int = f.storage.writes
	var beats: Array[Dictionary] = [library.beat(), library.beat("read", true)]
	assert_true(f.manager.stage_caption_history(beats, library.CHECKPOINT).ok)
	var prior: Dictionary = f.manager.get_profile_snapshot()
	assert_true(prior.witnessed_caption_variants.values()[0].presentation_signature.is_read_only())
	assert_same(f.manager.capture_restore_state().value.profile, prior)
	assert_true(f.manager.stage_caption_history(beats, library.CHECKPOINT).unchanged)
	assert_same(f.manager.get_profile_snapshot(), prior)
	var next_beats: Array[Dictionary] = [library.beat("unreached")]
	assert_true(f.manager.stage_caption_history(next_beats, "").ok)
	var witnessed: Dictionary = f.manager.get_profile_snapshot()
	assert_same(witnessed.dialogue_library, prior.dialogue_library)
	assert_same(witnessed.visited_line_ids, prior.visited_line_ids)
	assert_true(f.manager.stage_caption_history(next_beats, library.UNREACHED).ok)
	assert_same(witnessed.witnessed_caption_variants, f.manager.get_profile_snapshot().witnessed_caption_variants)
	assert_eq(prior.dialogue_library.checkpoints, [library.CHECKPOINT])
	assert_eq(prior.witnessed_caption_variants.size(), 2)
	assert_same(prior.preferences, f.manager.get_profile_snapshot().preferences)
	assert_eq(f.storage.writes, writes)
	for beat: Dictionary in beats:
		assert_true(f.manager.is_caption_variant_witnessed(beat))
	assert_eq(f.manager.get_dialogue_library().checkpoints, [library.CHECKPOINT, library.UNREACHED])
	assert_eq(f.manager.get_dialogue_library().witnesses.size(), 3)
	var revision: int = f.manager.get_profile_revision()
	assert_true(f.manager.stage_caption_history(beats, library.CHECKPOINT).unchanged)
	assert_eq(f.manager.get_profile_revision(), revision)
	assert_signal_emit_count(f.manager, "caption_variant_witness_changed", 3)
	assert_true(beats[0].presentation_signature.is_read_only())
	assert_same(prior.witnessed_caption_variants[library.key(beats[0])], beats[0])
	assert_true(f.manager.is_caption_variant_witnessed(library.beat()))
	assert_true(f.manager.flush_reading_history().ok)
	assert_eq(f.storage.writes, writes + 1)
	assert_true(f.manager.flush_reading_history().unchanged)
	assert_eq(f.storage.writes, writes + 1)
	var restarted := _manager(STORAGE.new(STORE_ROOT, OPS.new(f.ops.snapshot_persisted())))
	assert_eq(restarted.get_dialogue_library(), f.manager.get_dialogue_library())
	assert_true(restarted.is_caption_variant_witnessed(library.beat()))
	assert_true(library.CATALOGUE.configure([], [], {}).ok)


func test_staged_batch_rejects_an_invalid_tail_before_publishing_any_line() -> void:
	var f := _fixture()
	var first := _beat()
	var second := _beat("b")
	var beats: Array[Dictionary] = [first, {}]
	var before: Dictionary = f.manager.get_profile_snapshot()
	var events := []
	f.manager.caption_variant_witness_changed.connect(func(id: String, _seen: bool) -> void: events.append(id))
	f.manager.visited_history_changed.connect(func(id: String, _seen: bool) -> void: events.append(id))
	var failure := {"ok": false, "code": &"invalid_caption_witness", "path": "witnessed_caption_variants"}
	assert_eq(f.manager.stage_caption_history(beats, ""), failure)
	assert_eq(f.manager.mark_caption_variant_witnessed({}), failure)
	assert_same(f.manager.get_profile_snapshot(), before)
	assert_true(events.is_empty())
	beats[1] = second
	assert_true(f.manager.stage_caption_history(beats, "").ok)
	assert_true(f.manager.stage_caption_history(beats, "").unchanged)
	assert_eq(events, [_key(first), first.line_id, _key(second)])

func test_repeated_pair_lookup_reads_the_live_ledger_and_exact_descriptor() -> void:
	var lookup := LEDGER.new()
	var ledger := {}
	var pair := [_beat(), _beat()]
	for i in pair.size():
		var beat: Dictionary = pair[i]
		beat.beat_id += str(i)
		beat.presentation_signature = {"content_revision": "1", "variant_id": beat.beat_id}
		preload("res://scripts/domain/ReadOnlyData.gd").freeze(beat)
		ledger[_key(beat)] = beat.duplicate(true)
		assert_true(lookup.contains(ledger, beat))
	for beat: Dictionary in pair:
		assert_false(lookup.contains({}, beat))
		assert_false(lookup.contains({"another": beat}, beat))
		assert_true(lookup.contains(ledger, beat))
		ledger[_key(beat)].line_id = "changed"
		assert_false(lookup.contains(ledger, beat))


func test_shallow_freeze_cannot_hide_a_changed_signature() -> void:
	var lookup := LEDGER.new()
	var beat := _beat()
	beat.presentation_signature = {"content_revision": "1", "variant_id": beat.beat_id}
	beat.make_read_only()
	var ledger := {_key(beat): beat}
	assert_true(lookup.contains(ledger, beat))
	beat.presentation_signature.content_revision = "2"
	assert_false(lookup.contains(ledger, beat))


func test_same_size_caption_with_missing_or_malformed_field_has_no_id() -> void:
	for field: String in _beat():
		var beat := _beat()
		beat["unrelated"] = beat[field]
		beat.erase(field)
		assert_true(LEDGER.witness_id(beat).is_empty(), field)
		beat.erase("unrelated")
		for bad: Variant in [null, 1, " \t", {}, []]:
			beat[field] = bad
			assert_true(LEDGER.witness_id(beat).is_empty(), field)
