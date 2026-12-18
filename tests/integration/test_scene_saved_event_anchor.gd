extends "res://addons/gut/test.gd"
## Full public Run9/Save9 admission with authoritative current scene facts and
## compact reading positions. Live command authentication remains separate.
## Uses installed transition marker (not a fabricated notification registration).
const FIXTURE := preload("res://tests/support/SceneRunSaveFixture.gd")
const RUN := preload("res://scripts/domain/run/RunSnapshotSchema.gd")
const SAVE := preload("res://scripts/infrastructure/save/SaveDocumentSchema.gd")
const CONTRACT := preload("res://scripts/domain/narrative/SceneEventContract.gd")
const FROZEN_RUN := preload("res://scripts/narrative/FrozenRunContext.gd")
const READING := preload("res://scripts/narrative/SoloReadingSession.gd")
class PermissiveSceneAuthority:
	extends RefCounted
	var calls := 0
	func validate_scene_snapshot_semantics(_snapshot: Dictionary, _bundle: Dictionary) -> Dictionary:
		calls += 1
		return {"ok": true}

class AnchorBridgeProxy:
	extends RefCounted
	var delegate: Object
	var calls := 0
	func validate_scene_event_anchor(anchor: Dictionary, checkpoint: Dictionary) -> Dictionary:
		calls += 1
		return delegate.validate_scene_event_anchor(anchor, checkpoint)
	func validate_scene_event_anchors(anchors: Array[Dictionary], checkpoint: Dictionary) -> Dictionary:
		calls += 1
		return delegate.validate_scene_event_anchors(anchors, checkpoint)

var fixture: RefCounted
var setup_result: Dictionary = {}

func before_all() -> void:
	fixture = FIXTURE.new()
	setup_result = fixture.setup(get_tree())
	assert_true(setup_result.get("ok", false), str(setup_result))

func after_all() -> void:
	if fixture != null: fixture.close()

func _ready_fixture() -> bool:
	assert_true(setup_result.get("ok", false), "full fixture must be positively admitted: " + str(setup_result))
	return setup_result.get("ok", false)

func test_real_issuer_profile_reading_and_storage_pass_full_run_and_save_apis() -> void:
	if not _ready_fixture(): return
	var before: Dictionary = fixture.observed_state()
	assert_true(before.game.get("ok", false), "actual GameState backup capture succeeded")
	assert_true(before.root.get("ok", false), "actual durable issuer root capture succeeded")
	var run: Dictionary = RUN.validate(fixture.snapshot)
	assert_true(run.ok, str(run))
	var save: Dictionary = SAVE.validate(fixture.document)
	assert_true(save.ok, str(save))
	assert_true(fixture.setup_complete, "setup included real Profile and Save9 disk rereads")
	assert_eq(fixture.observed_state(), before, "admission does not mutate actual live owners")

func test_selected_receipt_projection_is_owned_frozen_and_matches_fresh_validation() -> void:
	if not _ready_fixture(): return
	var manifest := preload("res://scripts/narrative/DialogicEntryManifest.gd")
	var selected: Dictionary = manifest.scene_contract_tables()
	assert_true(selected.ok)
	if not selected.ok: return
	assert_true(selected.value.is_read_only())
	assert_true(selected.value.entries.is_read_only())
	assert_true(selected.value.entries.values()[0].is_read_only())
	assert_true(selected.bundle.is_read_only())
	assert_true(selected.bundle.scene_programme.entries.is_read_only())
	assert_true(is_same(selected.value, manifest.scene_contract_tables().value), "one immutable selected projection")
	var prepared := CONTRACT.validate_bundle_structure(selected.bundle)
	assert_true(prepared.ok)
	assert_true(is_same(prepared.value, selected.value), "selected immutable bundle reuses prepared tables")
	var draft: Dictionary = selected.bundle.duplicate(true)
	assert_true(manifest.prepared_scene_contract(draft).is_empty(), "equal detached input is not owner identity")
	var frozen_copy: Dictionary = selected.bundle.duplicate(true)
	FrozenPresentationContext._freeze(frozen_copy)
	assert_true(manifest.prepared_scene_contract(frozen_copy).is_empty(), "read-only flags do not grant owner identity")
	assert_true(RUN.validate_current_scene(fixture.snapshot.scene, selected.bundle).ok)
	var fresh := CONTRACT.validate_bundle_structure(draft)
	assert_true(fresh.ok)
	var passages := preload("res://scripts/narrative/ScenePassageCatalog.gd").inspect(fixture.bundle)
	assert_true(passages.ok, str(passages))
	if not passages.ok: return
	fresh.value["passages"] = passages.value.records
	assert_eq(selected.value, fresh.value)
	fresh.value.entries.clear()
	assert_false(manifest.scene_contract_tables().value.entries.is_empty())
	assert_true(RUN.validate_current_scene(fixture.snapshot.scene, fixture.bundle).ok)
	assert_false(fixture.snapshot.has("command_receipts"))
	var changed: Dictionary = draft
	changed.caption_registry.entries[0].lines[0].text = "Different registered caption."
	var changed_tables := CONTRACT.validate_bundle_structure(changed)
	assert_true(changed_tables.ok)
	assert_ne(changed_tables.value.fingerprint, selected.value.fingerprint, "arbitrary input is freshly derived")
	assert_false(RUN.validate_current_scene(fixture.snapshot.scene, changed).ok, "current state cannot select changed registration")

func test_selected_receipt_refusal_order_keeps_input_and_issuer_checks() -> void:
	assert_eq(CONTRACT.validate_selected_scene_receipts({"bad": Vector2.ZERO}, null).code,
		&"scene_receipt_invalid")
	assert_eq(CONTRACT.validate_selected_scene_receipts({}, null).code, &"scene_receipt_issuer_unbound")

func test_explicit_receipt_bundle_never_defaults_to_installed_story() -> void:
	var issuer := DesktopIdentityNonceIssuer.new()
	var selected := DialogicEntryManifest.scene_contract_tables()
	assert_true(selected.ok)
	if not selected.ok: return
	var result := CONTRACT.validate_selected_scene_receipts({}, issuer)
	assert_true(result.ok)
	assert_eq(CONTRACT.validate_scene_receipts({}, selected.bundle, issuer), result)
	assert_eq(CONTRACT.validate_scene_receipts({}, {}, issuer).code, &"scene_bundle_invalid")
	assert_eq(CONTRACT.validate_scene_receipts({}, {}, null).code, &"scene_receipt_issuer_unbound")
	assert_eq(CONTRACT.validate_scene_receipts({"bad": Vector2.ZERO}, {}, null).code, &"scene_receipt_invalid")

func test_scene_identity_comparison_preserves_canonical_equivalence_and_type() -> void:
	var values := [null, true, 0, 1, 1.0, INF, 9007199254740992, 9007199254740993,
		"", "run.01", &"run.01", "run.02", "葉\n", "é", "e\u0301", Vector2.ZERO,
		{"id": 1, "day": "A"}, {"day": "A", "id": 1}, [1], [1.0]]
	for left: Variant in values:
		var digest := CanonicalJsonWriter.sha256(left)
		for right: Variant in values:
			var expected := CONTRACT._same_types(left, right) and not digest.is_empty() and digest == CanonicalJsonWriter.sha256(right)
			assert_eq(RUN._scene_exact_value(left, right), expected)

func test_compact_admission_needs_no_historical_publication_callback() -> void:
	if not _ready_fixture(): return
	var bridge: Object = fixture.game._scene_event_bridge
	var proxy := AnchorBridgeProxy.new()
	proxy.delegate = bridge
	fixture.game._scene_event_bridge = proxy
	var admitted := RUN.validate(fixture.snapshot)
	fixture.game._scene_event_bridge = bridge
	assert_true(admitted.ok, str(admitted))
	assert_eq(proxy.calls, 0, "historical caption membership is not a compact Load condition")
	var changed: Dictionary = fixture.snapshot.duplicate(true)
	changed.narrative_checkpoint.reading_session.captions[0].line_id = "TEST.absent"
	assert_false(RUN.validate(changed).ok, "current caption references are checked afresh")
	assert_true(RUN.validate(fixture.snapshot).ok)

func test_run9_validation_shares_current_scene_and_reading_and_rechecks_edits() -> void:
	if not _ready_fixture(): return
	var source: Dictionary = fixture.snapshot.duplicate(true)
	var live_before: Dictionary = fixture.observed_state()
	var admitted: Dictionary = RUN.validate(source)
	assert_true(admitted.ok, str(admitted))
	if not admitted.ok: return
	var candidate: Dictionary = admitted.value.candidate
	assert_eq(candidate, fixture.snapshot, "admission preserves the saved facts")
	assert_true(is_same(candidate.scene, source.scene))
	assert_true(is_same(candidate.narrative_checkpoint, source.narrative_checkpoint))
	var edited: Dictionary = source.duplicate(true)
	edited.scene.notification["TEST.changed"] = true
	edited.narrative_checkpoint.reading_session.captions.clear()
	assert_false(RUN.validate(edited).ok, "changed reading and scene inputs are checked on the next call")
	assert_eq(candidate, fixture.snapshot, "editing a separate draft preserves the admitted candidate")
	assert_true(RUN.validate(source).ok)
	assert_eq(fixture.observed_state(), live_before, "validation leaves live owners unchanged")

func test_compact_player_save_retains_current_caption_and_bounded_encounters() -> void:
	if not _ready_fixture(): return
	var reading: Dictionary = fixture.snapshot.narrative_checkpoint.reading_session
	assert_eq(reading.schema_version, 7)
	assert_false(reading.has("ledger"), "player reading omits the traversal ledger")
	assert_false(reading.has("next_operation"), "player reading omits temporary traversal plans")
	assert_eq(reading.captions.size(), 1, "only the native current publication is stored")
	assert_true(reading.history_sections.size() >= 1 and reading.history_sections.size() <= 3)
	assert_eq(reading.history_sections.back().last_line_id, reading.position_id, "encounter history reaches the selected caption")
	var expanded: Dictionary = READING.expand_player_checkpoint(fixture.snapshot.narrative_checkpoint)
	assert_true(expanded.ok, str(expanded))
	if not expanded.ok: return
	assert_eq(expanded.value.reading_session.frontier.line_id, reading.position_id)
	assert_true(RUN.validate(fixture.snapshot).ok)
	assert_true(SAVE.validate(fixture.document).ok)
	var changed: Dictionary = fixture.snapshot.duplicate(true)
	changed.narrative_checkpoint.reading_session.position_id = "TEST.absent.current.line"
	assert_false(RUN.validate(changed).ok, "missing authored current position cannot restore")
	assert_false(SAVE.validate(fixture.document_for(changed)).ok)
	assert_true(RUN.validate(fixture.snapshot).ok)

func test_frozen_commands_are_authenticated_detached_and_rechecked_on_next_call() -> void:
	if not _ready_fixture(): return
	var original: Dictionary = fixture.snapshot.duplicate(true)
	var before: Dictionary = fixture.observed_state()
	var result: Dictionary = FROZEN_RUN.validate(fixture.snapshot)
	assert_true(result.ok, str(result))
	if not result.ok: return
	assert_false(result.has("scene_commands"), "Frozen current frame does not reconstruct historical commands")
	var expanded: Dictionary = READING.expand_player_checkpoint(fixture.snapshot.narrative_checkpoint)
	assert_true(expanded.ok, str(expanded))
	if not expanded.ok: return
	assert_eq(result.value.entry_contexts, expanded.value.reading_session.ledger.entry_contexts)
	result.value.entry_contexts.clear()
	assert_eq(fixture.snapshot, original)
	assert_true(RUN.validate(fixture.snapshot).ok, "returned frames cannot corrupt later admission")
	var changed: Dictionary = fixture.snapshot.duplicate(true)
	changed.scene.active_occurrence_id = "TEST.changed"
	assert_false(FROZEN_RUN.validate(changed).ok, "current frame identity is rechecked")
	assert_false(RUN.validate(changed).ok)
	assert_true(FROZEN_RUN.validate(fixture.snapshot).ok)
	assert_eq(fixture.observed_state(), before)

func test_compact_semantics_match_independent_expansion_and_recheck_on_each_call() -> void:
	if not _ready_fixture(): return
	var snapshot: Dictionary = fixture.snapshot.duplicate(true)
	var checkpoint: Dictionary = snapshot.narrative_checkpoint
	assert_eq(checkpoint.reading_session.schema_version, 7)
	assert_true(RUN.validate(snapshot).ok)
	assert_true(fixture.game.validate_scene_snapshot_semantics(snapshot, fixture.bundle).ok)
	var role: String = checkpoint.frozen_context.role
	checkpoint.frozen_context.role = "TEST.other"
	var direct: Dictionary = fixture.game.validate_scene_snapshot_semantics(snapshot, fixture.bundle)
	assert_eq(direct.code, &"reading_entry_context_mismatch")
	assert_eq(RUN.validate(snapshot).code, direct.code)
	checkpoint.frozen_context.role = role
	assert_true(RUN.validate(snapshot).ok)
	var expanded := READING.expanded_checkpoint_view(checkpoint)
	assert_true(expanded.ok, str(expanded))
	if not expanded.ok: return
	snapshot.narrative_checkpoint = expanded.value
	assert_eq(snapshot.narrative_checkpoint.reading_session.schema_version, 5)
	assert_true(RUN.validate(snapshot).ok)
	assert_true(fixture.game.validate_scene_snapshot_semantics(snapshot, fixture.bundle).ok)

func test_semantic_owner_does_not_reuse_another_issuers_frozen_proof() -> void:
	if not _ready_fixture(): return
	var foreign := preload("res://scripts/application/desktop/DesktopIdentityNonceIssuer.gd").new()
	var root := preload("res://tests/support/FakeDesktopIssuerRootStore.gd").new("cd".repeat(32), 1)
	assert_true(foreign.configure(root).ok)
	var original: Object = RUN._scene_issuer
	RUN._scene_issuer = foreign
	var refused: Dictionary = RUN.validate(fixture.snapshot)
	RUN._scene_issuer = original
	assert_false(refused.ok, "a differently bound GameState must still authenticate with its own issuer")
	assert_true(RUN.validate(fixture.snapshot).ok)

func test_custom_semantic_authority_cannot_bypass_receipt_authentication() -> void:
	if not _ready_fixture(): return
	var before: Dictionary = fixture.observed_state()
	var original_authority: Object = RUN._scene_authority
	var admitted: Dictionary = RUN.validate(fixture.snapshot)
	var changed: Dictionary = fixture.snapshot.duplicate(true)
	changed.scene.entry_id = "TEST.unregistered"
	var real_refused: Dictionary = RUN.validate(changed)
	var custom := PermissiveSceneAuthority.new()
	RUN._scene_authority = custom
	var custom_admitted: Dictionary = RUN.validate(fixture.snapshot)
	var calls_before_refusal: int = custom.calls
	var refused_run: Dictionary = RUN.validate(changed)
	var refused_save: Dictionary = SAVE.validate(fixture.document_for(changed))
	var calls_after_refusal: int = custom.calls
	RUN._scene_authority = original_authority
	assert_true(admitted.ok, str(admitted))
	assert_false(real_refused.ok, "current scene registration remains required")
	assert_true(custom_admitted.ok, str(custom_admitted))
	assert_eq(calls_before_refusal, 1, "valid input reaches the configured custom authority")
	assert_false(refused_run.ok, "Run independently rejects unregistered state with a custom authority")
	assert_false(refused_save.ok, "Save preserves independent current-state refusal")
	assert_eq(calls_after_refusal, calls_before_refusal, "unregistered state is refused before the permissive callback")
	assert_true(RUN.validate(fixture.snapshot).ok)
	assert_eq(fixture.observed_state(), before)

func test_compact_position_refuses_incompatible_programme_and_corrupt_receipts() -> void:
	if not _ready_fixture(): return
	var before: Dictionary = fixture.observed_state()
	var changed: Dictionary = fixture.snapshot.duplicate(true)
	changed.narrative_checkpoint.reading_session.registration_sha256 = "b".repeat(64)
	assert_false(RUN.validate(changed).ok, "compact positions require the installed programme")
	assert_false(SAVE.validate(fixture.document_for(changed)).ok)
	changed = fixture.snapshot.duplicate(true)
	changed.scene.entry_id = "TEST.unregistered"
	assert_false(RUN.validate(changed).ok, "current entry must remain registered")
	assert_false(SAVE.validate(fixture.document_for(changed)).ok)
	assert_true(RUN.validate(fixture.snapshot).ok)
	assert_eq(fixture.observed_state(), before, "refusal changes no live owner")

func test_live_anchor_validation_still_refuses_an_unpublished_caption() -> void:
	if not _ready_fixture(): return
	var changed: Dictionary = fixture.anchor.duplicate(true)
	changed.publication_id = "TEST.publication.not.retained"
	var checked: Dictionary = fixture.bridge.validate_scene_event_anchor(changed, fixture.snapshot.narrative_checkpoint)
	assert_false(checked.ok, "live commands cannot claim an unpublished current caption")

func test_other_occurrence_anchor_is_refused_by_authenticated_source_binding() -> void:
	if not _ready_fixture(): return
	# A receipt for a different occurrence is rejected before ledger membership:
	# make_scene_receipt requires anchor.session_id == semantic.source occurrence.
	# This assertion deliberately does not claim an authenticated membership test.
	var changed: Dictionary = fixture.anchor.duplicate(true)
	changed.session_id = "TEST.other.occurrence"
	var before: Dictionary = fixture.observed_state()
	assert_true(before.game.get("ok", false), "actual GameState backup capture succeeded")
	assert_true(before.root.get("ok", false), "actual durable issuer root capture succeeded")
	var rebuilt: Dictionary = fixture.rebuild_event(changed)
	assert_false(rebuilt.ok, "issuer-backed builder refuses a foreign occurrence anchor")
	var candidate: Dictionary = fixture.snapshot.duplicate(true)
	candidate.scene.active_occurrence_id = changed.session_id
	assert_false(RUN.validate(candidate).ok, "public Run also refuses unrebuilt foreign occurrence")
	assert_false(SAVE.validate(fixture.document_for(candidate)).ok, "public Save preserves current-frame refusal")
	assert_eq(fixture.observed_state(), before)


const CHECKPOINT_PORT := preload("res://scripts/application/run/SaveManagerCheckpointPort.gd")
const CANONICAL := preload("res://scripts/validation/CanonicalJsonWriter.gd")

# Reuse the admitted owner-backed fixture, retaining its original valid checkpoint
# as history under a later current checkpoint. No new story/issuer fixture is invented.
func _scene_document_with_retained_history() -> Dictionary:
	if not _ready_fixture(): return {}
	var document: Dictionary = fixture.document.duplicate(true)
	var previous: Dictionary = document.current_snapshot.duplicate(true)
	document.current_snapshot.snapshot.checkpoint_sequence += 1
	document.current_snapshot.snapshot.checkpoint_id = "%s:%d" % [
		document.current_snapshot.snapshot.run_id, document.current_snapshot.snapshot.checkpoint_sequence]
	document.recovery_journal = [previous]
	var admitted: Dictionary = SAVE.validate(document)
	assert_true(admitted.get("ok", false), "positive complete Save9 history prerequisite: " + str(admitted))
	return document if admitted.get("ok", false) else {}

func _scene_canonical(value: Variant) -> String:
	var encoded: Dictionary = CANONICAL.stringify(value)
	assert_true(encoded.get("ok", false), str(encoded))
	return str(encoded.get("value", ""))

func test_warm_scene_splice_preserves_history_and_admits_exact_document_proofs() -> void:
	var document := _scene_document_with_retained_history()
	if document.is_empty(): return
	var raw_proofs: Array = document.recovery_journal.duplicate(true)
	var normalized_proofs: Array = document.recovery_journal.duplicate(true)
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(normalized_proofs)
	var before := _scene_canonical(document)
	var raw_before := _scene_canonical(raw_proofs)
	var proofs_before := _scene_canonical(normalized_proofs)
	var normalized: Dictionary = CHECKPOINT_PORT._normalize_json_string_types(document)
	var outgoing: Dictionary = SAVE._validate_outgoing_document_proofs(normalized, raw_proofs, normalized_proofs)
	# Baseline fails specifically with scene journal proof count mismatch because
	# its shared splice normalizer replaces Save9's retained journal with [].
	assert_true(outgoing.get("ok", false), "warm Save9 must keep its proof-count binding: " + str(outgoing))
	if not outgoing.get("ok", false): return
	assert_eq(normalized.recovery_journal.size(), raw_proofs.size())
	assert_eq(_scene_canonical(normalized.recovery_journal), raw_before)
	var full: Dictionary = SAVE.validate(CHECKPOINT_PORT._normalize_json_string_types(document))
	assert_true(full.get("ok", false), str(full))
	if not full.get("ok", false): return
	assert_eq(_scene_canonical(outgoing.value.candidate), _scene_canonical(full.value.candidate),
		"optimized proof admission describes the same exact bytes as full validation")
	assert_eq(_scene_canonical(document), before, "normalization/admission leaves caller values unchanged")
	assert_eq(_scene_canonical(raw_proofs), raw_before)
	assert_eq(_scene_canonical(normalized_proofs), proofs_before)
	assert_true(outgoing.value.candidate.recovery_journal[0].snapshot.gameplay.is_read_only())
	assert_true(is_same(outgoing.value.candidate.recovery_journal[0], normalized_proofs[0]),
		"warm saves retain the exact admitted journal proof")


func test_scene_splice_still_refuses_missing_or_substituted_history_proofs() -> void:
	var document := _scene_document_with_retained_history()
	if document.is_empty(): return
	var before := _scene_canonical(document)
	var normalized: Dictionary = CHECKPOINT_PORT._normalize_json_string_types(document)
	var missing: Dictionary = SAVE._validate_outgoing_document_proofs(normalized, [], [])
	assert_false(missing.get("ok", false))
	assert_eq(missing.get("code"), &"invalid_recovery_journal")
	assert_eq(missing.get("message"), "scene journal proof count mismatch")
	var substituted: Array = document.recovery_journal.duplicate(true)
	substituted[0].snapshot.gameplay.coins += 1
	var substituted_before := _scene_canonical(substituted)
	var refused: Dictionary = SAVE._validate_outgoing_document_proofs(normalized, substituted, substituted.duplicate(true))
	assert_false(refused.get("ok", false))
	assert_eq(refused.get("code"), &"invalid_recovery_journal")
	assert_eq(refused.get("message"), "scene journal proof does not match its bundle")
	assert_eq(_scene_canonical(document), before)
	assert_eq(_scene_canonical(substituted), substituted_before, "refusal never repairs a substituted proof")

func test_restored_lifecycle_keeps_issued_continuation_sources_after_input_changes() -> void:
	if not _ready_fixture(): return
	var transaction: Dictionary = fixture.issuer.issue(&"transaction_id")
	assert_true(transaction.ok, str(transaction))
	if not transaction.ok: return
	var child: Dictionary = fixture.issuer.derive_child({"parent_receipt_id": transaction.value.issuer_receipt.receipt_id,
		"child_kind": "continuation_operation", "ordinal": 0, "source_ids": [fixture.identity.run_id]})
	assert_true(child.ok, str(child))
	if not child.ok: return
	var record: Dictionary = fixture.snapshot.lifecycle.duplicate()
	var original_source: String = fixture.identity.run_id
	var lineage: Dictionary = child.value.provenance.duplicate()
	lineage.source_ids = [original_source]
	record.restore_provenance = {"identity_allocation_receipt_id": transaction.value.issuer_receipt.receipt_id,
		"remap_receipt_id": child.value.child_id, "remap_receipt_provenance": lineage,
		"restore_transaction_id": transaction.value.token, "source_branch_id": fixture.identity.branch_id,
		"source_causal_day_instance": fixture.identity.causal_day_instance,
		"source_desktop_timeline_generation": fixture.identity.desktop_timeline_generation,
		"source_issuer_observed_counter": fixture.identity.causal_day_instance_issuer_receipt.counter,
		"transaction_remap_sha256": "{}".sha256_text()}
	var lifecycle := preload("res://scripts/domain/run/RunLifecycle.gd").new()
	assert_true(lifecycle.configure_scene_issuer(fixture.issuer).ok)
	assert_true(lifecycle.commit_restore(record).ok)
	lineage.source_ids.clear()
	record.restore_provenance.clear()
	var retained: Dictionary = lifecycle.to_dict().restore_provenance
	assert_eq(retained.remap_receipt_provenance.source_ids, [original_source])
	assert_true(retained.is_read_only())
	assert_true(retained.remap_receipt_provenance.source_ids.is_read_only())
	assert_true(lifecycle.commit_restore(lifecycle.to_dict()).ok)
	assert_same(lifecycle.to_dict().restore_provenance, retained)

func test_snapshot_number_scan_preserves_input_and_exact_errors() -> void:
	if not _ready_fixture(): return
	var snapshot: Dictionary = fixture.snapshot.duplicate(true)
	var clean := RUN.validate(snapshot)
	assert_true(clean.ok)
	if not clean.ok: return
	assert_same(clean.value.candidate, snapshot)
	snapshot.gameplay.money = 12.0
	var normalized := RUN.validate(snapshot)
	assert_true(normalized.ok, str(normalized))
	if not normalized.ok: return
	assert_eq(normalized.value.candidate.gameplay.money, 12)
	assert_eq(typeof(snapshot.gameplay.money), TYPE_FLOAT)
	assert_same(normalized.value.candidate.contacts, snapshot.contacts)
	snapshot.gameplay["extra"] = [0.5, {"bad": INF}]
	var refused := RUN.validate(snapshot)
	assert_eq(refused.code, &"invalid_primitive")
	assert_eq(refused.message, "non-finite number at $.gameplay.extra[1].bad")
	snapshot.checkpoint_sequence = float(snapshot.checkpoint_sequence)
	assert_eq(RUN.validate(snapshot).code, &"scene_initial_types_invalid")
