extends "res://addons/gut/test.gd"
# SaveManagerCheckpointPort's Task-6 consequence-admission checkpoint additions
# (Plan 02 Task 6, dwm-p2r.32). Controller ruling: this file is listed as Modify in the brief but
# did not exist on this branch -- created here per that ruling.
#
# dwm-p2r.35.3 remediation (finding A-C3): extended for the keyed-records document, occupied-slot
# conflict law, receipt-attached stored candidate, and the new read_pending_consequence_checkpoint()
# reader -- see SaveManagerCheckpointPort.gd's own updated doc comments for the frozen-law citations.

const SAVE_MANAGER_PATH := "res://autoload/SaveManager.gd"
const STORAGE_PATH := "res://scripts/infrastructure/storage/JsonFileStorage.gd"
const GATE_PATH := "res://scripts/application/transaction/ApplicationMutationGate.gd"
const CHECKPOINT_PORT_PATH := "res://scripts/application/run/SaveManagerCheckpointPort.gd"

const CANONICAL_JSON := preload("res://scripts/validation/CanonicalJsonWriter.gd")

var _scene_fixture: RefCounted
var _scene_scope: RefCounted

func before_all() -> void:
	_scene_scope = preload("res://tests/support/SceneValidationScope.gd").new()
	_scene_scope.install(true)
	_scene_fixture = preload("res://tests/support/SceneRunSaveFixture.gd").new()
	var setup: Dictionary = _scene_fixture.setup(get_tree())
	assert_true(setup.ok, str(setup))

func after_all() -> void:
	if _scene_fixture != null: _scene_fixture.close()
	if _scene_scope != null: _scene_scope.restore()

func _canonical_text(value: Variant) -> String:
	var emitted: Dictionary = CANONICAL_JSON.stringify(value)
	assert_true(emitted.get("ok", false), str(emitted))
	return str(emitted.get("value", ""))

func _isolated_wired() -> Dictionary:
	var created := TemporaryStorage.create("save_manager_consequence_checkpoint")
	assert_true(created.get("ok", false), str(created))
	if not created.get("ok", false):
		return {}
	var root: String = str(created["value"]).path_join("saves")
	var mkdir_error := DirAccess.make_dir_recursive_absolute(root)
	assert_eq(mkdir_error, OK)
	if mkdir_error != OK:
		return {}
	var storage: RefCounted = load(STORAGE_PATH).new(root)
	var manager: Node = load(SAVE_MANAGER_PATH).new()
	autofree(manager)
	assert_true(manager.initialize(storage)["ok"])
	var gate: RefCounted = load(GATE_PATH).new()
	var port: RefCounted = load(CHECKPOINT_PORT_PATH).new(manager)
	assert_true(port.configure_fatal_latch(gate)["ok"])
	return {"manager": manager, "gate": gate, "port": port, "root": root}

func _completion_snapshot() -> Dictionary:
	return _scene_fixture.snapshot.duplicate(true)


func _checkpoint_inputs(snapshot: Dictionary) -> Dictionary:
	var snapshot_input := {}
	for key: String in ["lifecycle", "gameplay", "contacts", "desktop", "scene"]:
		snapshot_input[key] = snapshot[key].duplicate(true)
	snapshot_input.applied_effect_transaction_ids = []
	snapshot_input.applied_variable_transaction_ids = []
	snapshot_input.command_receipts = {}
	var board := preload("res://scripts/domain/minesweeper/DesktopBoardState.gd").new()
	var prepared: Dictionary = board.prepare_player_restore_scene(snapshot.desktop.board, _scene_fixture.issuer)
	assert_true(prepared.ok, str(prepared))
	if not prepared.ok: return {}
	assert_true(board.commit(prepared.value.candidate).ok)
	snapshot_input.desktop.board = board.read_state()
	return {"snapshot_input": snapshot_input, "dialogic_checkpoint": snapshot.narrative_checkpoint,
		"route_id": "scene", "active_app_id": null, "audio_context": {},
		"content_version": snapshot.content_version}


func _write_full_result(wired: Dictionary, snapshot: Dictionary) -> void:
	assert_true(wired["manager"]._journal.reset(snapshot["run_id"]).get("ok", false))
	var lease: Dictionary = wired["gate"].acquire(&"causal_transaction")
	assert_true(lease.get("ok", false))
	var prepared: Dictionary = wired["port"].prepare(_checkpoint_inputs(snapshot), &"post_result",
		{"kind": &"autosave", "reason": &"automatic"})
	assert_true(prepared.get("ok", false), JSON.stringify(prepared))
	if prepared.get("ok", false):
		assert_true(wired["port"].commit(prepared["value"]["candidate"]).get("ok", false))
	assert_true(wired["gate"].release(&"causal_transaction", lease["value"]["token"]).get("ok", false))


func test_restart_preserves_completed_post_result_autosave() -> void:
	var wired := _isolated_wired()
	if wired.is_empty():
		return
	var snapshot := _completion_snapshot()
	snapshot["desktop"]["consequence"]["causal_sequence"] = 1
	snapshot["desktop"]["consequence"]["run_revision"] = 1
	snapshot["desktop"]["consequence"]["pending"] = null
	snapshot["gameplay"]["money"] = 777
	snapshot["gameplay"]["minesweeper_app_rounds_finished_today"] = 1
	_write_full_result(wired, snapshot)
	var fresh_manager: Node = load(SAVE_MANAGER_PATH).new()
	autofree(fresh_manager)
	assert_true(fresh_manager.initialize(load(STORAGE_PATH).new(wired.root)).get("ok", false))
	var document: Dictionary = preload("res://scripts/validation/StrictJson.gd").parse_object(
		FileAccess.get_file_as_string(str(wired.root).path_join("autosave.json")))["value"]
	assert_eq(document.current_snapshot.checkpoint_kind, "post_result")
	assert_eq(document.current_snapshot.snapshot.gameplay.money, 777)
	assert_eq(document.current_snapshot.snapshot.gameplay.minesweeper_app_rounds_finished_today, 1)
	assert_null(document.current_snapshot.snapshot.desktop.consequence.pending)


## --- Autosave splice law (perf/terminal-settlement-3) -------------------------------------------
## The port may stringify only the NEW current bundle plus a tiny envelope and splice in the
## journal-remembered canonical text of the earlier bundles, but the bytes on disk must equal what
## one whole-document CanonicalJsonWriter.stringify(document) + "\n" produces. These tests pin that
## law on real SaveManager + JsonFileStorage + CheckpointJournal wiring.

const DOCUMENT_SCHEMA := preload("res://scripts/infrastructure/save/SaveDocumentSchema.gd")
## Existing saves may contain strings matching the former writer placeholders.
const SPLICE_SENTINELS := ["\u0001dwm-splice-current\u0001", "\u0001dwm-splice-journal-0\u0001",
	"\u0001dwm-splice-journal-1\u0001"]


## Reports the first differing offset instead of dumping two ~450 KB documents into the log.
func _assert_same_bytes(actual: PackedByteArray, expected: PackedByteArray, label: String) -> void:
	if actual == expected:
		assert_true(true, label)
		return
	var first_difference := mini(actual.size(), expected.size())
	for index: int in range(mini(actual.size(), expected.size())):
		if actual[index] != expected[index]:
			first_difference = index
			break
	var window_start := maxi(0, first_difference - 40)
	assert_true(false, "%s: actual %d bytes vs expected %d bytes, first difference at byte %d; actual[%d..]=%s expected[%d..]=%s" % [
		label, actual.size(), expected.size(), first_difference, window_start,
		actual.slice(window_start, mini(actual.size(), first_difference + 40)).get_string_from_utf8().json_escape(),
		window_start,
		expected.slice(window_start, mini(expected.size(), first_difference + 40)).get_string_from_utf8().json_escape()])


## Drives ONE post_result autosave commit of `snapshot` through the real port (money varied so
## consecutive bundles differ) and returns the prepared candidate; its autosave_document is the very
## Dictionary the port serialised.
func _commit_autosave(wired: Dictionary, snapshot: Dictionary, money: int, dialogic: Dictionary = {}) -> Dictionary:
	var edited := snapshot.duplicate(true)
	edited["gameplay"]["money"] = money
	var inputs := _checkpoint_inputs(edited)
	if not dialogic.is_empty(): inputs.snapshot_input.gameplay.story_flags = dialogic
	var lease: Dictionary = wired["gate"].acquire(&"causal_transaction")
	assert_true(lease.get("ok", false), JSON.stringify(lease))
	var prepared: Dictionary = wired["port"].prepare(inputs, &"post_result",
		{"kind": &"autosave", "reason": &"automatic"})
	assert_true(prepared.get("ok", false), JSON.stringify(prepared))
	var candidate: Dictionary = prepared["value"]["candidate"] if prepared.get("ok", false) else {}
	if not candidate.is_empty():
		var committed: Dictionary = wired["port"].commit(candidate)
		assert_true(committed.get("ok", false), JSON.stringify(committed))
	assert_true(wired["gate"].release(&"causal_transaction", lease["value"]["token"]).get("ok", false))
	return candidate


func _written_autosave(wired: Dictionary) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(str(wired["root"]).path_join("autosave.json"))


func _assert_autosave_matches_full_writer(wired: Dictionary, candidate: Dictionary, label: String) -> void:
	var expected := _canonical_text(candidate["autosave_document"]) + "\n"
	_assert_same_bytes(_written_autosave(wired), expected.to_utf8_buffer(), label)


func test_autosave_bytes_equal_the_full_canonical_writer_across_three_commits() -> void:
	var wired := _isolated_wired()
	if wired.is_empty(): return
	var snapshot := _completion_snapshot()
	assert_true(wired.manager._journal.reset(snapshot.run_id).ok)
	for money: int in [101, 202, 303]:
		var candidate := _commit_autosave(wired, snapshot, money)
		assert_eq(candidate.autosave_document.recovery_journal, [])
		var current: Dictionary = candidate.journal_candidate.current
		var rebuilt: Dictionary = DOCUMENT_SCHEMA.build(&"autosave", null, &"automatic", current, [])
		assert_true(rebuilt.ok, str(rebuilt))
		_assert_same_bytes(_written_autosave(wired), (_canonical_text(rebuilt.value) + "\n").to_utf8_buffer(),
			"current Scene save equals the full canonical writer")
		_assert_autosave_matches_full_writer(wired, candidate, "current Scene save")


func test_autosave_bytes_survive_snapshot_strings_equal_to_splice_sentinels() -> void:
	var wired := _isolated_wired()
	if wired.is_empty():
		return
	var snapshot := _completion_snapshot()
	assert_true(wired["manager"]._journal.reset(str(snapshot["run_id"])).get("ok", false))
	var poisoned := {"sentinels": SPLICE_SENTINELS.duplicate(), "nested": {"current": SPLICE_SENTINELS[0]}}
	var first := _commit_autosave(wired, snapshot, 11, poisoned)
	var first_text := _canonical_text((first["autosave_document"] as Dictionary)["current_snapshot"])
	for sentinel: String in SPLICE_SENTINELS:
		var token := _canonical_text(sentinel)
		assert_eq(token, "\"\\u0001" + sentinel.substr(1, sentinel.length() - 2) + "\\u0001\"",
			"the writer escapes the sentinel's control characters")
		assert_gt(first_text.count(token), 0, "the poisoned bundle carries the emitted token " + token)
	_assert_autosave_matches_full_writer(wired, first, "poisoned first autosave")
	var second := _commit_autosave(wired, snapshot, 22, poisoned)
	_assert_autosave_matches_full_writer(wired, second, "poisoned second autosave (journal-0 text contains every token)")
	var third := _commit_autosave(wired, snapshot, 33, poisoned)
	assert_eq(((third["autosave_document"] as Dictionary)["recovery_journal"] as Array).size(), 0)
	_assert_autosave_matches_full_writer(wired, third, "poisoned third autosave (both journal texts contain every token)")


func test_committed_autosave_remembers_the_document_bundle_under_the_texts_own_gate() -> void:
	var wired := _isolated_wired()
	if wired.is_empty():
		return
	var snapshot := _completion_snapshot()
	assert_true(wired["manager"]._journal.reset(str(snapshot["run_id"])).get("ok", false))
	var journal: RefCounted = wired["manager"]._journal
	# Asserted before the reads below: a nonexistent call aborts the test function outright, which
	# GUT records as risky rather than failed.
	assert_true(journal.has_method("get_retained_bundle_document"),
		"the journal must serve back the document bundle a commit remembered")
	if not journal.has_method("get_retained_bundle_document"):
		return

	var first := _commit_autosave(wired, snapshot, 101)
	var first_id := str(first["checkpoint_id"])
	var written_bundle: Dictionary = (first["autosave_document"] as Dictionary)["current_snapshot"]
	var remembered: Dictionary = journal.get_retained_bundle_document(first_id)
	assert_false(remembered.is_empty(), "a committed autosave remembers its document bundle")
	assert_eq(_canonical_text(remembered), _canonical_text(written_bundle),
		"the remembered document bundle emits the bytes this commit wrote for that bundle")
	assert_true(CANONICAL_JSON._deep_same(remembered, written_bundle),
		"...and deep-equals the document's own current bundle")
	assert_false(journal.get_retained_bundle_text(first_id).is_empty(),
		"the proven text is remembered beside it")

	# The gate: the caller edits the outgoing current bundle in place between prepare and commit.
	# Those bytes are written and accepted -- that is the law -- while the journal retains the
	# UNEDITED bundle under the same id, so neither proof may be remembered for it.
	var edited := snapshot.duplicate(true)
	edited["gameplay"]["money"] = 202
	var lease: Dictionary = wired["gate"].acquire(&"causal_transaction")
	assert_true(lease.get("ok", false), JSON.stringify(lease))
	var prepared: Dictionary = wired["port"].prepare(_checkpoint_inputs(edited), &"post_result",
		{"kind": &"autosave", "reason": &"automatic"})
	assert_true(prepared.get("ok", false), JSON.stringify(prepared))
	var candidate: Dictionary = prepared["value"]["candidate"]
	var second_id := str(candidate["checkpoint_id"])
	candidate.autosave_document = candidate.autosave_document.duplicate(true)
	candidate.autosave_document.current_snapshot.snapshot.gameplay.money = 999
	assert_true(wired["port"].commit(candidate).get("ok", false))
	assert_true(wired["gate"].release(&"causal_transaction", lease["value"]["token"]).get("ok", false))
	var written_text := FileAccess.get_file_as_string(str(wired["root"]).path_join("autosave.json"))
	var reparsed: Dictionary = preload("res://scripts/validation/StrictJson.gd").parse_object(
		written_text)["value"]
	var written_gameplay: Dictionary = ((reparsed["current_snapshot"] as Dictionary)["snapshot"] as Dictionary)["gameplay"]
	assert_eq(int(written_gameplay["money"]), 999, "the edited bundle is what was written, as today")
	assert_eq(journal.get_retained_bundle_text(second_id), "",
		"a text that does not describe the retained bundle is not remembered")
	assert_true(journal.get_retained_bundle_document(second_id).is_empty(),
		"neither is the document bundle: the next save would compose this entry from a bundle these bytes do not describe")


func _as_json_string_types(value: Variant) -> Variant:
	match typeof(value):
		TYPE_STRING_NAME:
			return String(value)
		TYPE_ARRAY:
			var converted_array: Array = []
			for item: Variant in value as Array:
				converted_array.append(_as_json_string_types(item))
			return converted_array
		TYPE_DICTIONARY:
			var converted_dictionary: Dictionary = {}
			for raw_key: Variant in value as Dictionary:
				var key: Variant = String(raw_key) if typeof(raw_key) == TYPE_STRING_NAME else raw_key
				converted_dictionary[key] = _as_json_string_types((value as Dictionary)[raw_key])
			return converted_dictionary
		_:
			return value


## --- Permanent env-gated prepare profile (dwm-634.3 session 4 Step 2 (b)) ----------------------
## prepare() gains the same DWM_CHECKPOINT_PROFILE=1 record commit() already emits, scoped
## "save_checkpoint_prepare" and stamped with the five phase names below through the existing
## static _profile_phase(); results flow through _profile_result(), which prints the
## `DWM_CHECKPOINT_PROFILE {json}` line. The record's FIELDS (elapsed_us, ok, per-phase micros) are
## asserted by the archived benchmark log in evidence/minesweeper_click_latency, not here, matching
## how the commit-side markers are covered; this test pins the scope and phase names in the source
## and guards that a profiled autosave prepare still succeeds.
const PREPARE_PROFILE_PHASES := ["view_capture_us", "run_snapshot_build_us", "journal_prepare_us",
	"document_build_us", "backup_us"]


func test_prepare_emits_a_permanent_env_gated_profile_record() -> void:
	var source := FileAccess.get_file_as_string(CHECKPOINT_PORT_PATH)
	assert_false(source.is_empty(), "the port source must be readable")
	assert_true(source.contains('"scope": "save_checkpoint_prepare"'),
		"prepare() builds a profile record scoped save_checkpoint_prepare")
	for phase: String in PREPARE_PROFILE_PHASES:
		assert_true(source.contains('_profile_phase(profile, "' + phase + '"'),
			"prepare() stamps the " + phase + " phase through _profile_phase")

	# Behavioural guard: an autosave disk_write so document_build_us and backup_us are exercised.
	var wired := _isolated_wired()
	if wired.is_empty():
		return
	var snapshot := _completion_snapshot()
	assert_true(wired["manager"]._journal.reset(str(snapshot["run_id"])).get("ok", false))
	var lease: Dictionary = wired["gate"].acquire(&"causal_transaction")
	assert_true(lease.get("ok", false), JSON.stringify(lease))
	OS.set_environment("DWM_CHECKPOINT_PROFILE", "1")
	var prepared: Dictionary = wired["port"].prepare(_checkpoint_inputs(snapshot), &"post_result",
		{"kind": &"autosave", "reason": &"automatic"})
	OS.unset_environment("DWM_CHECKPOINT_PROFILE")
	assert_true(prepared.get("ok", false), JSON.stringify(prepared))
	if prepared.get("ok", false):
		var candidate: Dictionary = prepared["value"]["candidate"]
		assert_false(str(candidate.get("checkpoint_id", "")).is_empty(),
			"a profiled prepare still issues a checkpoint_id")
		assert_eq(str(candidate["checkpoint_id"]), str(prepared["value"]["checkpoint_id"]))
		assert_not_null(candidate.get("autosave_document"), "the autosave document was built under profiling")
		assert_not_null(candidate.get("storage_backup"), "the storage backup was captured under profiling")
	assert_true(wired["gate"].release(&"causal_transaction", lease["value"]["token"]).get("ok", false))


func test_spliced_normalization_preserves_validation_and_refusal_results() -> void:
	var wired := _isolated_wired()
	if wired.is_empty(): return
	var snapshot := _completion_snapshot()
	assert_true(wired.manager._journal.reset(str(snapshot.run_id)).get("ok", false))
	_commit_autosave(wired, snapshot, 101)
	var candidate := _commit_autosave(wired, snapshot, 202)
	var original: Dictionary = candidate.autosave_document
	var proofs: Array = original.recovery_journal.duplicate(true)
	for fault: String in ["none", "engine_text", "unknown_member", "invalid_current", "wrong_journal_type"]:
		var document := original.duplicate(true)
		match fault:
			"engine_text":
				document.current_snapshot.snapshot.narrative_checkpoint[&"history_probe"] = &"kept"
			"unknown_member": document["unexpected"] = 1.0
			"invalid_current": document.current_snapshot["unexpected"] = true
			"wrong_journal_type": document.recovery_journal = 3
		var before := _canonical_text(document)
		var baseline: Dictionary = DOCUMENT_SCHEMA.validate_outgoing(
			_as_json_string_types(document), proofs)
		var candidate_result: Dictionary = DOCUMENT_SCHEMA.validate_outgoing(
			wired.port._normalize_json_string_types(document), proofs)
		assert_true(preload("res://scripts/validation/CanonicalJsonWriter.gd")._deep_same(
			candidate_result, _as_json_string_types(baseline)), "same exact normalized result/refusal: " + fault)
		assert_eq(_canonical_text(document), before, "normalization never edits caller: " + fault)


func test_storage_rollback_failure_retains_sparse_owner_diagnostic() -> void:
	var f := _isolated_wired()
	if f.is_empty(): return
	var captured: Dictionary = f.port.capture()
	assert_true(captured.ok, str(captured))
	if not captured.ok: return
	var backup := {"journal_backup": captured.value.backup,
		"storage_backup": {"relative_path": "autosave.json", "existed": true,
			"validated_text": "not a save document"}}
	var before := backup.duplicate(true)
	# The real storage owner rejects this preimage before writing and returns
	# its normal sparse failure {ok, code, message, fatal}, without details.
	var result: Dictionary = f.port.rollback(backup)
	assert_false(result.ok)
	assert_eq(result.code, &"APPLICATION_FATAL")
	var failure: Dictionary = result.details.failure
	assert_eq(failure.source, "save_checkpoint")
	assert_eq(failure.code, "fatal_rollback_failed")
	var diagnostics: Array = failure.details.diagnostics
	assert_eq(diagnostics.size(), 2)
	assert_true(diagnostics[0].ok)
	assert_eq(diagnostics[1].owner_id, "save_storage")
	assert_eq(diagnostics[1].operation, "rollback")
	assert_eq(diagnostics[1].code, "outgoing_validation_failed")
	assert_false(diagnostics[1].message.is_empty())
	assert_eq(diagnostics[1].details, {})
	assert_eq(backup, before, "diagnostic projection leaves the retained backup unchanged")

func test_checkpoint_diagnostic_normalization_keeps_malformed_supplied_details_visible() -> void:
	var f := _isolated_wired()
	if f.is_empty(): return
	var raw := [{"owner_id": "save_storage", "operation": "rollback",
		"result": {"ok": false, "code": "TEST.storage_failed", "message": "refused", "details": null}}]
	var before := raw.duplicate(true)
	var result: Dictionary = f.port._fatal_rollback("rollback", "TEST.run", raw)
	assert_eq(result.code, &"APPLICATION_FATAL")
	var diagnostic: Dictionary = result.details.failure.details.diagnostics[0]
	assert_eq(diagnostic.owner_id, "fatal_diagnostic_projector")
	assert_eq(diagnostic.details.reason, "malformed_diagnostic")
	assert_eq(raw, before)


func test_checkpoint_and_manual_saves_flush_staged_caption_history() -> void:
	var wired := _isolated_wired()
	if wired.is_empty(): return
	var profile: Node = autofree(load("res://autoload/ProfileManager.gd").new())
	assert_true(profile.initialize(load(STORAGE_PATH).new(wired.root)).ok)
	assert_true(wired.manager.configure_new_run_profile_owner(profile).ok)
	var snapshot := _completion_snapshot()
	assert_true(wired.manager._journal.reset(snapshot.run_id).ok)
	var beat := {"beat_id": "TEST.buffered.caption", "line_id": "TEST.buffered.line",
		"owning_entry_id": "TEST.buffered.entry", "presentation_signature": {"variant_id": "checkpoint"}}
	for variant: String in ["checkpoint", "slot", "backup"]:
		var beats: Array[Dictionary] = [beat.merged({"presentation_signature": {"variant_id": variant}}, true)]
		assert_true(profile.stage_caption_history(beats, "").ok)
		match variant:
			"checkpoint":
				assert_false(_commit_autosave(wired, snapshot, 123).is_empty())
			"slot":
				assert_true(wired.manager.save_latest_to_slot(1).ok)
			"backup":
				var prepared: Dictionary = wired.manager.prepare_backup_action("save", "slot:2")
				assert_true(prepared.ok, str(prepared))
				if not prepared.ok: return
				var saved: Dictionary = wired.manager.commit_backup_action(prepared.value.token)
				assert_true(saved.ok, str(saved))
		var restarted: Node = autofree(load("res://autoload/ProfileManager.gd").new())
		assert_true(restarted.initialize(load(STORAGE_PATH).new(wired.root)).ok)
		assert_true(restarted.is_caption_variant_witnessed(beats[0]), variant)


func test_autosave_commit_rechecks_a_replaced_snapshot_after_preparation() -> void:
	var wired := _isolated_wired()
	if wired.is_empty(): return
	var snapshot := _completion_snapshot()
	assert_true(wired.manager._journal.reset(snapshot.run_id).ok)
	_commit_autosave(wired, snapshot, 101)
	var before := _written_autosave(wired)
	var lease: Dictionary = wired.gate.acquire(&"causal_transaction")
	assert_true(lease.ok)
	var prepared: Dictionary = wired.port.prepare(_checkpoint_inputs(snapshot), &"post_result",
		{"kind": &"autosave", "reason": &"automatic"})
	assert_true(prepared.ok)
	if prepared.ok:
		var candidate: Dictionary = prepared.value.candidate
		var current: Dictionary = candidate.autosave_document.current_snapshot
		assert_same(current.snapshot, candidate.journal_candidate.current.snapshot)
		assert_true(current.snapshot.is_read_only())
		var replacement := (current.snapshot as Dictionary).duplicate(true)
		replacement.checkpoint_id = "unrelated"
		current.snapshot = replacement
		var committed: Dictionary = wired.port.commit(candidate)
		assert_false(committed.ok)
		assert_eq(committed.code, &"outgoing_validation_failed")
		assert_true(committed.checkpoint_untouched)
		assert_eq(_written_autosave(wired), before)
	assert_true(wired.gate.release(&"causal_transaction", lease.value.token).ok)

func test_validated_bundle_comparison_preserves_kind_types_and_detached_values() -> void:
	var port := preload("res://scripts/application/run/SaveManagerCheckpointPort.gd")
	var original := {"checkpoint_kind": "post_result", "snapshot": _completion_snapshot()}
	var other := original.duplicate()
	assert_true(port._same_validated_bundle(original, other))
	other.checkpoint_kind = "line"
	assert_false(port._same_validated_bundle(original, other))
	other.checkpoint_kind = &"post_result"
	assert_false(port._same_validated_bundle(original, other))
	assert_true(port._same_validated_bundle(other, original))
	other = original.duplicate(true)
	assert_true(port._same_validated_bundle(original, other))
	other.snapshot.gameplay.money = float(original.snapshot.gameplay.money)
	assert_false(port._same_validated_bundle(original, other))
	other = original.merged({"unexpected": true})
	assert_false(port._same_validated_bundle(original, other))
