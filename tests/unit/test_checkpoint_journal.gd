extends GutTest

const JOURNAL := preload("res://scripts/infrastructure/save/CheckpointJournal.gd")
const RUN := preload("res://scripts/domain/run/RunSnapshotSchema.gd")
const SAVE := preload("res://scripts/infrastructure/save/SaveDocumentSchema.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")

var scope := preload("res://tests/support/SceneValidationScope.gd").new()
var fixture := preload("res://tests/support/SceneRunSaveFixture.gd").new()
var journal: CheckpointJournal
var run_id: String

func before_all() -> void:
	scope.install(true)
	var setup: Dictionary = fixture.setup(get_tree())
	assert_true(setup.ok, str(setup))
	run_id = fixture.snapshot.run_id

func after_all() -> void:
	fixture.close()
	scope.restore()

func before_each() -> void:
	journal = JOURNAL.new()
	assert_true(journal.reset(run_id).ok)

func _snapshot(sequence: int) -> Dictionary:
	return fixture.snapshot.merged({"checkpoint_sequence": sequence,
		"checkpoint_id": "%s:%d" % [run_id, sequence]}, true)

func _bundle(sequence: int, kind: String = "line") -> Dictionary:
	return {"checkpoint_kind": kind, "snapshot": _snapshot(sequence)}

func _commit(sequence: int, kind: StringName) -> void:
	var prepared := journal.prepare_record(_snapshot(sequence), kind)
	assert_true(prepared.ok, str(prepared))
	if prepared.ok: assert_true(journal.commit_prepared(prepared.value.candidate).ok)

func test_prepare_checks_kind_run_sequence_and_proof_without_consuming_a_cursor() -> void:
	var before: Dictionary = journal.capture_state().value.backup
	assert_eq(journal.get_current_bundle().code, &"empty_journal")
	assert_eq(journal.peek_next_sequence("other").code, &"run_mismatch")
	assert_eq(journal.prepare_record({}, &"unknown").code, &"unknown_checkpoint_kind")
	var stale := _snapshot(5)
	assert_eq(journal.prepare_record(stale, &"line", stale).code, &"sequence_mismatch")
	var foreign := _snapshot(1).merged({"run_id": "other"}, true)
	assert_eq(journal.prepare_record(foreign, &"line", foreign).code, &"run_mismatch")
	var malformed := _snapshot(1).merged({"unexpected": 1}, true)
	assert_false(journal.prepare_record(malformed, &"line").ok)
	assert_false(journal.prepare_record(malformed, &"line", malformed.duplicate()).ok)
	var valid := _snapshot(1)
	var admitted := RUN.validate(valid)
	assert_true(admitted.ok, str(admitted))
	var proved := journal.prepare_record(valid, &"line", admitted.value.candidate)
	assert_true(proved.ok, str(proved))
	var checked := journal.prepare_record(valid, &"line")
	assert_true(checked.ok, str(checked))
	assert_same(proved.value.candidate.current.snapshot, checked.value.candidate.current.snapshot)
	assert_true(checked.value.candidate.current.snapshot.gameplay.is_read_only())
	assert_eq(journal.capture_state().value.backup, before)
	assert_eq(journal.peek_next_sequence(run_id).value.checkpoint_sequence, 1)

func test_every_supported_record_advances_once_and_writes_only_current() -> void:
	var kinds: Array = ["line"]
	kinds.append_array(SAVE.CHECKPOINT_KINDS.filter(func(kind: String) -> bool: return kind != "line"))
	for i in kinds.size():
		var sequence := i + 1
		var prepared := journal.prepare_record(_snapshot(sequence), StringName(kinds[i]))
		assert_true(prepared.ok, str(prepared))
		if not prepared.ok: return
		var candidate: Dictionary = prepared.value.candidate
		assert_eq(candidate.earlier, [])
		assert_eq(journal.commit_prepared(candidate).value.checkpoint_id, _snapshot(sequence).checkpoint_id)
		assert_eq(journal.commit_prepared(candidate).code, &"duplicate_commit")
		assert_eq(journal.get_current_bundle().value.bundle.checkpoint_kind, kinds[i])
		assert_eq(journal.get_bundles_for_disk(), [])
		assert_eq(journal.peek_next_sequence(run_id).value.checkpoint_sequence, sequence + 1)

func test_new_run_reset_and_restore_replace_cursor_and_invalidate_old_proofs() -> void:
	_commit(1, &"line")
	_commit(2, &"manual_save")
	var prior: Dictionary = journal.capture_state().value.backup
	var previous_id: String = prior.current.snapshot.checkpoint_id
	assert_true(journal.remember_committed_bundle_text(previous_id, "prior"))
	var initial := _bundle(1, "day_start")
	var reset := {"candidate_kind": "reset", "current": initial, "earlier": [],
		"run_id": run_id, "next_sequence": 2}
	assert_true(journal.commit_prepared(reset).ok)
	assert_eq(journal.commit_prepared(reset).code, &"duplicate_commit")
	assert_eq(journal.capture_state().value.backup.current, initial)
	assert_eq(journal.get_retained_bundle_text(previous_id), "")
	assert_true(journal.remember_committed_bundle_text(initial.snapshot.checkpoint_id, "new"))
	assert_true(journal.restore_state(prior).ok)
	assert_eq(journal.capture_state().value.backup, prior)
	assert_eq(journal.get_retained_bundle_text(initial.snapshot.checkpoint_id), "")
	assert_eq(journal.peek_next_sequence(run_id).value.checkpoint_sequence, 3)
	assert_true(journal.reset(run_id).ok)
	assert_false(journal.has_current_bundle())

func test_seed_selects_an_admitted_checkpoint_and_keeps_older_history_only_for_rollback() -> void:
	var first := _bundle(1, "day_start")
	var selected := _bundle(2)
	var current := _bundle(3, "manual_save")
	var built := SAVE.build(&"slot", 1, &"manual", current, [first, selected])
	assert_true(built.ok, str(built))
	if not built.ok: return
	var mixed: Dictionary = built.value.merged({"recovery_journal": [first, selected, {"snapshot": {}}]}, true)
	var missing := journal.prepare_seed(mixed, _bundle(7))
	assert_eq(missing.code, &"selected_bundle_missing")
	var prepared := journal.prepare_seed(mixed, selected)
	assert_true(prepared.ok, str(prepared))
	if not prepared.ok: return
	assert_eq(prepared.value.diagnostics.size(), 1)
	assert_eq(prepared.value.diagnostics[0].index, 3)
	assert_false(journal.has_current_bundle())
	var seed: Dictionary = prepared.value.candidate
	assert_true(journal.commit_prepared(seed).ok)
	assert_true(journal.commit_prepared(seed).ok)
	assert_eq(journal.get_current_bundle().value.bundle, selected)
	assert_eq(journal.capture_state().value.backup.earlier, [first])
	assert_eq(journal.get_bundles_for_disk(), [])
	assert_true(journal.remember_committed_bundle_text(selected.snapshot.checkpoint_id, WRITER.stringify(selected).value, selected))
	var changed: Dictionary = selected.snapshot.merged({"gameplay": selected.snapshot.gameplay.merged({"money": 7}, true)}, true)
	var replacement: Dictionary = JOURNAL.seed_candidate({"snapshot": changed, "checkpoint_kind": "line"})
	assert_true(journal.commit_prepared(replacement).ok)
	assert_eq(journal.get_retained_bundle_text(selected.snapshot.checkpoint_id), "")
	assert_eq(journal.current_bundle_for_save().snapshot.gameplay.money, 7)
	assert_eq(journal.capture_state().value.backup.earlier, [])
	var before: Dictionary = journal.capture_state().value.backup
	assert_false(journal.commit_prepared(replacement.merged({"next_sequence": 99}, true)).ok)
	assert_eq(journal.capture_state().value.backup, before)

func test_loading_a_long_recovery_journal_bounds_lines_manual_saves_and_semantic_anchors() -> void:
	var earlier: Array = []
	for i in 40:
		for kind: String in ["line", "manual_save", "post_result"]:
			earlier.append(_bundle(earlier.size() + 1, kind))
	earlier.reverse()
	var current := _bundle(121)
	var prepared := journal.prepare_seed({"current_snapshot": current, "recovery_journal": earlier}, current)
	assert_true(prepared.ok, str(prepared))
	if not prepared.ok: return
	assert_true(journal.commit_prepared(prepared.value.candidate).ok)
	var retained: Array = journal.capture_state().value.backup.earlier
	var by_kind := {"line": [], "manual_save": [], "post_result": []}
	var last := 0
	for bundle: Dictionary in retained:
		assert_gt(bundle.snapshot.checkpoint_sequence, last)
		last = bundle.snapshot.checkpoint_sequence
		by_kind[bundle.checkpoint_kind].append(last)
	assert_eq(earlier.front().snapshot.checkpoint_sequence, 120)
	assert_eq(by_kind.line.size(), 32)
	assert_eq(by_kind.line.front(), 25)
	assert_eq(by_kind.manual_save.size(), 32)
	assert_eq(by_kind.manual_save.front(), 26)
	assert_eq(by_kind.post_result, [117, 120])
	assert_eq(journal.get_bundles_for_disk(), [])
	assert_eq(journal.current_bundle_for_save(), current)

func test_recovery_keeps_sparse_anchors_and_the_newest_lines_without_manual_saves() -> void:
	var earlier: Array[Dictionary] = [_bundle(1, "choice"), _bundle(2, "safe_marker")]
	for sequence in range(3, 38):
		earlier.append(_bundle(sequence))
	var retained := JOURNAL._retained(earlier)
	assert_eq(retained.size(), 34)
	assert_same(retained[0], earlier[0])
	assert_same(retained[1], earlier[1])
	assert_same(retained[2], earlier[5])
	assert_same(retained.back(), earlier.back())
	assert_eq(earlier.size(), 37)

func test_canonical_proofs_follow_exact_current_and_recovered_bundles() -> void:
	var old := _bundle(1)
	var current := _bundle(2, "post_result")
	var old_id: String = old.snapshot.checkpoint_id
	var current_id: String = current.snapshot.checkpoint_id
	assert_false(journal.remember_committed_bundle_text(current_id, "bytes"))
	var seed := JOURNAL.seed_candidate(current, [old])
	assert_true(journal.commit_prepared(seed).ok)
	assert_false(journal.remember_committed_bundle_text(old_id, "old"))
	assert_false(journal.remember_committed_bundle_text(current_id, ""))
	var current_text: String = WRITER.stringify(current).value
	assert_true(journal.remember_committed_bundle_text(current_id, current_text, current))
	assert_same(journal.get_retained_bundle_document(current_id), current)
	assert_eq(journal.get_retained_bundle_text(current_id), current_text)
	assert_true(current.snapshot.gameplay.is_read_only())
	var text: String = WRITER.stringify(old).value
	for edit: Dictionary in [{"content_version": float(old.snapshot.content_version)}, {"bogus": true}]:
		var changed := old.merged({"snapshot": old.snapshot.merged(edit, true)}, true)
		assert_false(journal.remember_written_retained_bundle(old_id, text, changed))
	assert_false(journal.remember_written_retained_bundle("absent", text, old))
	assert_false(journal.remember_written_retained_bundle(old_id, "", old))
	assert_false(journal.remember_written_retained_bundle(old_id, text, old.merged({"bogus": true})))
	assert_true(journal.remember_written_retained_bundle(old_id, text, old))
	assert_same(journal.get_retained_bundle_document(old_id), old)
	var refused := journal.prepare_record(_snapshot(5), &"line")
	assert_false(refused.ok)
	assert_eq(journal.get_retained_bundle_text(old_id), text)
	assert_true(journal.remember_committed_bundle_text(current_id, current_text))
	assert_true(journal.get_retained_bundle_document(current_id).is_empty())
	_commit(3, &"line")
	for id: String in [old_id, current_id]:
		assert_eq(journal.get_retained_bundle_text(id), "")
		assert_true(journal.get_retained_bundle_document(id).is_empty())
	assert_false(journal.remember_written_retained_bundle(old_id, text, old))

func test_matching_unvalidated_history_cannot_authorize_reuse() -> void:
	var current := _bundle(2)
	var earlier := _bundle(1)
	for invalid: Dictionary in [
		earlier.merged({"extra": true}),
		earlier.merged({"snapshot": earlier.snapshot.merged({"unknown": true})}, true),
		earlier.merged({"snapshot": earlier.snapshot.merged({"content_version": float(earlier.snapshot.content_version)}, true)}, true)]:
		var id: String = invalid.snapshot.checkpoint_id
		assert_true(journal.commit_prepared(JOURNAL.seed_candidate(current, [invalid])).ok)
		assert_false(journal.remember_written_retained_bundle(id, WRITER.stringify(invalid).value, invalid))
		assert_true(journal.get_retained_bundle_text(id).is_empty())

func test_hashes_match_canonical_state_after_commit_restore_and_reset() -> void:
	_commit(1, &"line")
	var first: Dictionary = journal.capture_state().value.backup
	var first_hash := journal.state_hash()
	assert_eq(first_hash, WRITER.sha256(first))
	assert_eq(journal.current_bundle_hash(), WRITER.sha256(first.current))
	_commit(2, &"manual_save")
	var second: Dictionary = journal.capture_state().value.backup
	assert_ne(journal.state_hash(), first_hash)
	assert_eq(journal.state_hash(), WRITER.sha256(second))
	assert_eq(journal.current_bundle_hash(), WRITER.sha256(second.current))
	assert_true(journal.restore_state(first).ok)
	assert_eq(journal.state_hash(), first_hash)
	assert_eq(journal.current_bundle_hash(), WRITER.sha256(first.current))
	assert_true(journal.reset(run_id).ok)
	assert_eq(journal.current_bundle_hash(), "")
	assert_eq(journal.state_hash(), WRITER.sha256(journal.capture_state().value.backup))

func test_hashes_track_mutable_children_of_shallow_read_only_backups() -> void:
	var snapshot := _snapshot(1).duplicate(true)
	var current := {"snapshot": snapshot, "checkpoint_kind": "line"}
	current.make_read_only()
	var backup := {"current": current, "earlier": [], "next_sequence": 2, "run_id": run_id}
	assert_true(journal.restore_state(backup).ok)
	var initial_state := journal.state_hash()
	var initial_bundle := journal.current_bundle_hash()
	snapshot.checkpoint_id = "changed"
	assert_ne(journal.state_hash(), initial_state)
	assert_ne(journal.current_bundle_hash(), initial_bundle)
	assert_eq(journal.state_hash(), WRITER.sha256(backup))
	assert_eq(journal.current_bundle_hash(), WRITER.sha256(current))

func test_hashes_track_retained_history_with_mutable_nested_values() -> void:
	var earlier_snapshot := _snapshot(1).duplicate(true)
	var earlier_bundle := {"snapshot": earlier_snapshot, "checkpoint_kind": "line"}
	earlier_bundle.make_read_only()
	var backup := {"current": _bundle(2), "earlier": [earlier_bundle], "next_sequence": 3, "run_id": run_id}
	assert_true(journal.restore_state(backup).ok)
	var initial_state := journal.state_hash()
	var initial_current := journal.current_bundle_hash()
	earlier_snapshot.checkpoint_id = "changed"
	assert_ne(journal.state_hash(), initial_state)
	assert_eq(journal.state_hash(), WRITER.sha256(backup))
	assert_eq(journal.current_bundle_hash(), initial_current)

func test_hashes_track_mutable_array_inside_a_read_only_snapshot() -> void:
	var entries := ["first"]
	var snapshot := _snapshot(1).merged({"entries": entries})
	snapshot.make_read_only()
	var current := {"snapshot": snapshot, "checkpoint_kind": "line"}
	var backup := {"current": current, "earlier": [], "next_sequence": 2, "run_id": run_id}
	assert_true(journal.restore_state(backup).ok)
	var before := journal.state_hash()
	var bundle_before := journal.current_bundle_hash()
	entries.append("second")
	assert_ne(journal.state_hash(), before)
	assert_ne(journal.current_bundle_hash(), bundle_before)
	assert_eq(journal.state_hash(), WRITER.sha256(backup))
	assert_eq(journal.current_bundle_hash(), WRITER.sha256(current))

func test_journal_hash_checks_nested_typed_arrays_before_caching() -> void:
	var indices: Array[int] = [1]
	var current := {"items": indices}
	current.make_read_only()
	var backup := {"current": current, "earlier": [], "next_sequence": 2, "run_id": run_id}
	assert_true(journal.restore_state(backup).ok)
	var before := journal.state_hash()
	var bundle_before := journal.current_bundle_hash()
	indices.append(2)
	assert_ne(journal.state_hash(), before)
	assert_ne(journal.current_bundle_hash(), bundle_before)
	assert_eq(journal.state_hash(), WRITER.sha256(backup))
	assert_eq(journal.current_bundle_hash(), WRITER.sha256(current))

func test_journal_hash_keeps_canonical_fallback_and_preserves_hash_order() -> void:
	for id: String in [run_id, "test" + String.chr(11)]:
		for item: Variant in [0.95, -0.0, &"value", String.chr(11), 0.9500000000000001, Vector2.ZERO]:
			var current := {"items": [item]}
			var backup := {"current": current, "earlier": [], "next_sequence": 2, "run_id": id}
			assert_true(journal.restore_state(backup).ok)
			assert_eq(journal.current_bundle_hash(), WRITER.sha256(current))
			assert_eq(journal.state_hash(), WRITER.sha256(backup))
			assert_eq(journal.current_bundle_hash(), WRITER.sha256(current))
