extends "res://addons/gut/test.gd"

const MANAGER := preload("res://autoload/SaveManager.gd")
const PORT := preload("res://scripts/application/backup/BackupPresentationPort.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")
const GATE := preload("res://scripts/application/transaction/ApplicationMutationGate.gd")
const CANONICAL := preload("res://scripts/validation/CanonicalJsonWriter.gd")

# Restoration is doubled; admission and atomic writes use current scene data.
class RestoreFixture extends "res://autoload/SaveManager.gd":
	var restore_unavailable := false
	var restore_failure_code := &"fixture_restore_unavailable"
	var restore_prepares := 0
	var restore_commits := 0
	func _prepare_restore(locator: Dictionary, _expected_revision: String = "") -> Dictionary:
		var read: Dictionary = _storage.read_text(str(locator["relative_path"]))
		if not read.get("ok", false): return read
		var parsed: Dictionary = STRICT_JSON.parse_object(str(read["value"]))
		if not parsed.get("ok", false): return parsed
		restore_prepares += 1
		if restore_unavailable:
			return {"ok": false, "code": restore_failure_code}
		var bundle: Dictionary = parsed.value.current_snapshot
		return {"ok": true, "value": {"prepared": {
			"bundle": bundle, "checkpoint_id": bundle["snapshot"]["checkpoint_id"]}}}
	func commit_prepared_restore(_prepared: Dictionary) -> Dictionary:
		restore_commits += 1
		return {"ok": true, "value": {"restored": true}}

# Compare the frozen full-result baseline with the actual production write helper.
# As above, restore execution is doubled; presentation, consent, capture, journal,
# exact-text validation and atomic storage use their real owners.
class QuickWriteProbe extends "res://tests/support/ManualSaveWitnessPort.gd":
	var helper_calls := 0
	var compact_successes := 0
	var validation_texts: Array[String] = []
	var restore_commits := 0
	func _capture_saved_time() -> Dictionary:
		return {"unix_seconds": 0, "utc_offset_minutes": 0, "hhmm": "00:00"}
	func _document_text_validator(text: String) -> Dictionary:
		validation_texts.append(text)
		return super._document_text_validator(text)
	func _write_document_text_validator(text: String, validated_texts: Dictionary) -> Dictionary:
		helper_calls += 1
		var result := super._write_document_text_validator(text, validated_texts)
		if result.get("ok", false) and result.get("value") is Dictionary and result.value.is_empty():
			compact_successes += 1
		return result
	func _prepare_restore(locator: Dictionary, _expected_revision: String = "") -> Dictionary:
		var read: Dictionary = _storage.read_text(str(locator["relative_path"]))
		if not read.get("ok", false): return read
		var parsed: Dictionary = STRICT_JSON.parse_object(str(read["value"]))
		if not parsed.get("ok", false): return parsed
		var bundle: Dictionary = parsed.value.current_snapshot
		return {"ok": true, "value": {"prepared": {
			"bundle": bundle, "checkpoint_id": bundle["snapshot"]["checkpoint_id"]}}}
	func commit_prepared_restore(_prepared: Dictionary) -> Dictionary:
		restore_commits += 1
		return {"ok": true, "value": {"restored": true}}

class Capture extends RefCounted:
	var result: Dictionary = {"ok": false, "code": &"fixture_capture_unavailable"}
	func capture() -> Dictionary:
		return result.duplicate(true)

class Admission extends RefCounted:
	var allowed := true
	func guard() -> Dictionary:
		return {"ok": allowed, "code": &"ok" if allowed else &"fixture_source_changed"}

var _scene_fixture := preload("res://tests/support/SceneRunSaveFixture.gd").new()
var _scope := preload("res://tests/support/SceneValidationScope.gd").new()
var _snapshot := {}

func before_all() -> void:
	_scope.install(true)
	var setup: Dictionary = _scene_fixture.setup(get_tree())
	assert_true(setup.get("ok", false), str(setup))
	if not setup.get("ok", false): return
	_snapshot = _scene_fixture.snapshot
	var adopted: Dictionary = _scene_fixture.game.apply_restore_silent({"snapshot": _snapshot})
	assert_true(adopted.get("ok", false), str(adopted))

func after_all() -> void:
	_scene_fixture.close()
	_scope.restore()

var _manager: Node
var files: RefCounted
var storage: RefCounted
var gate: RefCounted
var port: RefCounted

func before_each() -> void:
	files = FILES.new()
	storage = STORAGE.new("memory/quick-actions", files)
	gate = GATE.new()
	_manager = RestoreFixture.new()
	assert_true(_manager.initialize(storage).get("ok", false))
	assert_true(_manager.configure_mutation_gate(gate).get("ok", false))
	_seed()
	port = PORT.new()
	assert_true(port.configure(_manager).get("ok", false))

func after_each() -> void:
	_manager.free()

func _seed() -> void:
	var bundle: Dictionary = _scene_fixture.document.current_snapshot
	var prepared: Dictionary = _manager._journal.prepare_seed(_scene_fixture.document, bundle)
	assert_true(prepared.get("ok", false), str(prepared))
	if not prepared.get("ok", false): return
	assert_true(_manager._journal.commit_prepared(prepared.value.candidate).get("ok", false))

func _save_quick() -> void:
	var prepared: Dictionary = port.prepare_quick_action("save")
	assert_true(prepared.get("ok", false))
	if prepared.get("ok", false):
		assert_true(port.commit_action(prepared["value"]["token"]).get("ok", false))

func _advance_source() -> void:
	var snapshot: Dictionary = _manager.get_latest_stable_checkpoint()["value"]["bundle"]["snapshot"].duplicate(true)
	snapshot["checkpoint_sequence"] += 1
	snapshot["checkpoint_id"] = str(snapshot["run_id"]) + ":" + str(snapshot["checkpoint_sequence"])
	var prepared: Dictionary = _manager._journal.prepare_record(snapshot, &"day_start")
	assert_true(prepared.get("ok", false))
	assert_true(_manager._journal.commit_prepared(prepared["value"]["candidate"]).get("ok", false))

func test_empty_quick_save_uses_single_use_token_and_real_atomic_write() -> void:
	var backup: Dictionary = _manager._journal.capture_state().value.backup
	assert_eq(_manager._journal.state_hash(), CANONICAL.stringify(backup).value.sha256_text())
	assert_eq(_manager._journal.current_bundle_hash(), CANONICAL.stringify(backup.current).value.sha256_text())
	var before: Dictionary = files.snapshot_persisted()
	var capability: Dictionary = port.get_quick_capability("save")
	assert_true(capability.value.enabled)
	assert_eq(capability.value.status_key, "")
	var prepared: Dictionary = port.prepare_quick_action("save")
	assert_true(prepared.get("ok", false))
	assert_false(prepared.value.confirmation_required)
	assert_eq(prepared.value.confirmation_kind, "none")
	assert_eq(files.snapshot_persisted(), before, "preparation cannot write")
	assert_true(port.commit_action(prepared.value.token).get("ok", false))
	assert_true(storage.exists("quicksave.json"))
	assert_false(port.commit_action(prepared.value.token).get("ok", false))
	assert_false(port.is_quick_condition_current(capability.value.condition), "durable target revision changed")
	assert_true(port.get_quick_capability("save").value.enabled, "proved normal Quick replacement stays direct")
	assert_false(_manager._pending_deferred_save)

func test_quick_does_not_cancel_preexisting_backup_consent() -> void:
	var pending: Dictionary = port.prepare_action("save", "slot:2")
	assert_true(pending.get("ok", false))
	var sequence: int = _manager._backup_action_sequence
	assert_false(port.get_quick_capability("save").value.enabled)
	assert_eq(port.prepare_quick_action("save").status_key, "unavailable")
	assert_eq(port.prepare_quick_action("load").status_key, "unavailable", "pending consent owns the surface even when Quick is empty")
	assert_eq(_manager._backup_action_sequence, sequence)
	assert_true(_manager._backup_actions.has(pending.value.token))
	assert_true(port.commit_action(pending.value.token).get("ok", false), "original consent remains usable")

func test_only_explicit_nonfatal_guard_facts_produce_please_wait_without_future_save() -> void:
	var before: Dictionary = files.snapshot_persisted()
	assert_true(_manager.acquire_save_lock(&"scene_transition").get("ok", false))
	var waiting: Dictionary = port.prepare_quick_action("save")
	assert_eq(waiting.status_key, "unavailable", "F5 never presents a temporary wait promise")
	assert_eq(port.prepare_quick_action("load").status_key, "please_wait")
	assert_false(_manager._pending_deferred_save)
	assert_true(_manager.release_save_lock(&"scene_transition").get("ok", false))
	assert_eq(files.snapshot_persisted(), before, "release never flushes a Quick request")
	assert_false(port.is_quick_condition_current(waiting.condition))
	var lease: Dictionary = gate.acquire(&"causal_transaction")
	assert_eq(port.prepare_quick_action("save").status_key, "unavailable", "F5 remains unavailable under an active gate")
	assert_eq(port.prepare_quick_action("load").status_key, "please_wait")
	assert_true(gate.release(&"causal_transaction", lease.value.token).get("ok", false))
	assert_eq(port.prepare_quick_action("load").status_key, "no_quick_save", "empty is not temporary")
	assert_true(gate.latch_fatal({"source": "fixture", "phase": "test", "code": "fixture_fatal", "details": {}}).get("ok", false))
	assert_eq(port.prepare_quick_action("save").status_key, "unavailable")
	assert_eq(port.prepare_quick_action("load").status_key, "unavailable", "fatal custody takes priority over an empty record")
	assert_eq(files.snapshot_persisted(), before)

func test_quick_save_does_not_require_restore_preparation() -> void:
	_save_quick()
	_manager.restore_unavailable = true
	var before: Dictionary = files.snapshot_persisted()
	assert_true(port.get_quick_capability("save").value.enabled)
	var prepared: Dictionary = port.prepare_quick_action("save")
	assert_true(prepared.get("ok", false), str(prepared))
	assert_eq(_manager.restore_prepares, 0, "Save never prepares the overwritten state")
	assert_eq(files.snapshot_persisted(), before, "preparation cannot write")
	if prepared.get("ok", false):
		assert_true(port.commit_action(prepared.value.token).get("ok", false))
	assert_eq(_manager.restore_prepares, 0)
	assert_true(_manager._backup_actions.is_empty())

func test_empty_quick_load_reports_absence_without_token_write_or_queued_work() -> void:
	var persisted: Dictionary = files.snapshot_persisted()
	var journal: Dictionary = _manager._journal.capture_state()
	var capability: Dictionary = port.get_quick_capability("load")
	assert_false(capability.value.enabled)
	assert_eq(capability.value.status_key, "no_quick_save")
	var refused: Dictionary = port.prepare_quick_action("load")
	assert_false(refused.ok)
	assert_eq(refused.status_key, "no_quick_save")
	assert_true(port.is_quick_condition_current(refused.condition))
	assert_eq(_manager._backup_action_sequence, 0)
	assert_true(_manager._backup_actions.is_empty())
	assert_true(port._pending.is_empty())
	assert_eq(_manager.restore_commits, 0)
	assert_false(_manager._pending_deferred_save)
	assert_eq(_manager._journal.capture_state(), journal)
	assert_eq(files.snapshot_persisted(), persisted)
	_save_quick()
	assert_false(port.is_quick_condition_current(refused.condition), "new Quick bytes retire the prior absence fact")
	assert_true(port.get_quick_capability("load").value.enabled)
	assert_eq(_manager.restore_commits, 0, "creating a later Quick never replays the refused load")

func test_quick_save_can_replace_a_target_without_display_metadata() -> void:
	files._persisted["memory/quick-actions/quicksave.json"] = "old development data".to_utf8_buffer()
	var journal: Dictionary = _manager._journal.capture_state()
	var inspected: Dictionary = _manager.inspect_backup("quick")
	assert_eq(inspected.value.reason, "unreadable")
	assert_false(inspected.value.loadable)
	var prepared: Dictionary = port.prepare_quick_action("save")
	assert_true(prepared.get("ok", false), str(prepared))
	assert_eq(_manager.restore_prepares, 0)
	assert_eq(_manager._journal.capture_state(), journal)
	if prepared.get("ok", false):
		assert_true(port.commit_action(prepared.value.token).get("ok", false))
	assert_eq(_manager.inspect_backup("quick").value.state, "occupied")

func test_quick_load_reports_preparation_failure_without_mutation() -> void:
	_save_quick()
	var persisted: Dictionary = files.snapshot_persisted()
	var journal: Dictionary = _manager._journal.capture_state()
	var sequence: int = _manager._backup_action_sequence
	_manager.restore_unavailable = true
	var inspected: Dictionary = _manager.inspect_backup("quick")
	assert_true(inspected.value.loadable, "listing does not certify restoration")
	assert_eq(_manager.restore_prepares, 0)
	assert_eq(port.prepare_quick_action("load").status_key, "unavailable")
	assert_eq(_manager.restore_prepares, 1, "only the selected Load prepares")
	assert_true(_manager._backup_actions.is_empty())
	assert_true(port._pending.is_empty())
	assert_eq(_manager._backup_action_sequence, sequence)
	assert_eq(files.snapshot_persisted(), persisted)
	assert_eq(_manager._journal.capture_state(), journal)
	assert_eq(_manager.restore_commits, 0)

func test_quick_load_requires_single_use_consent() -> void:
	_save_quick()
	var prepared: Dictionary = port.prepare_quick_action("load")
	assert_true(prepared.get("ok", false), str(prepared))
	if not prepared.get("ok", false): return
	assert_true(prepared.value.confirmation_required)
	assert_eq(prepared.value.confirmation_kind, "replace_progress")
	assert_eq(prepared.value.record.family, "scene")
	assert_eq(_manager.restore_prepares, 1)
	assert_eq(_manager.restore_commits, 0, "preparation never restores")
	port.cancel_action(prepared.value.token)
	assert_false(port.commit_action(prepared.value.token).get("ok", false))
	var accepted: Dictionary = port.prepare_quick_action("load")
	assert_true(accepted.get("ok", false), str(accepted))
	if not accepted.get("ok", false): return
	assert_true(port.commit_action(accepted.value.token).get("ok", false))
	assert_eq(_manager.restore_commits, 1)

func test_load_source_binding_is_owner_enforced_and_condition_checks_do_not_prepare_restore() -> void:
	_save_quick()
	var prepared: Dictionary = _manager.prepare_quick_backup_action("load")
	assert_true(prepared.get("ok", false))
	var count: int = _manager.restore_prepares
	for index: int in range(4):
		assert_true(_manager.is_quick_condition_current(prepared.value.condition))
	assert_eq(_manager.restore_prepares, count, "cheap revalidation never prepares restore participants")
	assert_eq(prepared.value.condition.keys().size(), 2)
	assert_false(JSON.stringify(prepared.value.condition).contains("fixture-run"), "no raw source identity or snapshot escapes")
	var detached: Dictionary = prepared.value.condition.duplicate(true)
	detached["signature"] = "tampered"
	assert_false(_manager.is_quick_condition_current(detached))
	_advance_source()
	assert_false(_manager.is_quick_condition_current(prepared.value.condition))
	assert_eq(_manager.commit_backup_action(prepared.value.token).get("code"), &"stale_backup_source")
	assert_eq(_manager.restore_commits, 0)

func test_load_does_not_require_available_capture_but_available_capture_drift_invalidates() -> void:
	_save_quick()
	var capture := Capture.new()
	assert_true(_manager.configure_backup_capture_provider(Callable(capture, "capture")).get("ok", false))
	assert_false(port.get_quick_capability("save").value.enabled)
	var load_action: Dictionary = port.prepare_quick_action("load")
	assert_true(load_action.get("ok", false), "stable source is enough for Load")
	port.cancel_action(load_action.value.token)
	capture.result = _scene_capture().result
	load_action = port.prepare_quick_action("load")
	assert_true(load_action.get("ok", false))
	capture.result["value"]["audio_context"] = {"fixture_changed": true}
	assert_false(port.is_quick_condition_current(load_action.value.condition))
	assert_eq(port.commit_action(load_action.value.token).status_key, "unavailable")
	assert_eq(_manager.restore_commits, 0)

func test_title_and_refused_source_cannot_prepare_or_commit_quick() -> void:
	var title := PORT.new()
	assert_true(title.configure(_manager, "title").get("ok", false))
	for action: String in ["save", "load", "delete"]:
		assert_false(title.get_quick_capability(action).value.enabled)
		assert_eq(title.prepare_quick_action(action).status_key, "unavailable")
	var admission := Admission.new()
	var guarded := PORT.new()
	assert_true(guarded.configure(_manager, "in_run", Callable(admission, "guard")).get("ok", false))
	var prepared: Dictionary = guarded.prepare_quick_action("save")
	assert_true(prepared.get("ok", false))
	admission.allowed = false
	assert_false(guarded.is_quick_condition_current(prepared.value.condition))
	assert_eq(guarded.commit_action(prepared.value.token).status_key, "unavailable")
	assert_true(_manager._backup_actions.is_empty())
	assert_false(storage.exists("quicksave.json"))


func _scene_capture() -> Capture:
	var snapshot_input: Dictionary = _scene_fixture.game.capture_run_snapshot_input().duplicate()
	# This Run-only fixture has no Board restore participant to install its empty retry ledger.
	var live_board: Dictionary = snapshot_input.desktop.board.merged({"command_receipts": {}}, true)
	snapshot_input.desktop = snapshot_input.desktop.merged({"board": live_board}, true)
	var expanded: Dictionary = preload("res://scripts/narrative/SoloReadingSession.gd").expand_player_checkpoint(_snapshot.narrative_checkpoint)
	assert_true(expanded.get("ok", false), str(expanded))
	var capture := Capture.new()
	capture.result = {"ok": true, "value": {"snapshot_input": snapshot_input,
		"route_id": "scene", "active_app_id": null,
		"dialogic_checkpoint": expanded.value,
		"audio_context": {}, "content_version": _snapshot.content_version}}
	return capture

func test_capture_provider_and_guard_are_immutable_and_guard_arity_is_checked() -> void:
	var capture := _scene_capture()
	var other := _scene_capture()
	var available := func() -> bool: return true
	var wrong_arity := func(_value: Variant) -> bool: return true
	assert_eq(_manager.configure_backup_capture_provider(capture.capture, wrong_arity).code, &"invalid_backup_capture_provider")
	assert_true(_manager.configure_backup_capture_provider(capture.capture, available).ok)
	assert_true(_manager.configure_backup_capture_provider(capture.capture, available).ok)
	assert_eq(_manager.configure_backup_capture_provider(other.capture, available).code, &"backup_capture_already_configured")
	assert_eq(_manager.configure_backup_capture_provider(capture.capture).code, &"backup_capture_already_configured")
	assert_true(_manager._capture_backup_inputs().ok, "refused replacement leaves the original binding usable")


func test_legacy_slot_is_replaceable_only_after_explicit_overwrite_confirmation() -> void:
	var legacy := '{"schema_version":1,"kind":"slot","slot_id":1,"game_state":{}}'.to_utf8_buffer()
	files._persisted["memory/quick-actions/slot_1.json"] = legacy
	var records: Array = port.get_projection().value.records
	var record: Dictionary = records[2]
	assert_eq(record.reason, "older_version")
	assert_false(record.actions.load)
	assert_true(record.actions.save)
	var prepared: Dictionary = port.prepare_action("save", "slot:1")
	assert_true(prepared.get("ok", false), str(prepared))
	if not prepared.get("ok", false): return
	assert_true(prepared.value.confirmation_required)
	assert_eq(prepared.value.confirmation_kind, "overwrite")
	assert_eq(files.snapshot_persisted()["memory/quick-actions/slot_1.json"], legacy)
	var committed: Dictionary = port.commit_action(prepared.value.token)
	assert_true(committed.get("ok", false), str(committed))
	assert_eq(port.get_projection().value.records[2].state, "occupied")


func _quick_equivalence_setup(write_variant: String) -> Capture:
	_manager.free()
	files = FILES.new()
	storage = STORAGE.new("memory/quick-actions", files)
	gate = GATE.new()
	_manager = QuickWriteProbe.new()
	_manager.write_variant = write_variant
	assert_true(_manager.initialize(storage).get("ok", false))
	assert_true(_manager.configure_mutation_gate(gate).get("ok", false))
	_seed()
	port = PORT.new()
	assert_true(port.configure(_manager).get("ok", false))
	var capture := _scene_capture()
	assert_true(_manager.configure_backup_capture_provider(capture.capture).get("ok", false))
	return capture

func _commit_quick_with_proof(prepared: Dictionary) -> Dictionary:
	assert_true(prepared.get("ok", false), str(prepared))
	if not prepared.get("ok", false): return {}
	var token: String = prepared.value.token
	var candidate: Dictionary = _manager._backup_actions[token].duplicate(true)
	var emitted: Dictionary = CANONICAL.stringify(candidate.document)
	assert_true(emitted.get("ok", false), str(emitted))
	if not emitted.get("ok", false): return {}
	var expected_text: String = emitted.value + "\n"
	var helper_before: int = _manager.helper_calls
	var strict_before: int = _manager.validation_texts.size()
	var committed: Dictionary = port.commit_action(token)
	assert_true(committed.get("ok", false), str(committed))
	if not committed.get("ok", false): return {}
	var helper_delta: int = _manager.helper_calls - helper_before
	var strict_delta: int = _manager.validation_texts.size() - strict_before
	assert_gte(helper_delta, 2, "modern F5 validates outgoing and promoted text through the write helper")
	assert_eq(strict_delta, 0, "the prepared document already owns the exact outgoing text")
	assert_eq(_manager.compact_successes, _manager.helper_calls, "every matching write uses its prepared proof")
	var persisted: Dictionary = files.snapshot_persisted()
	assert_eq(persisted["memory/quick-actions/quicksave.json"], expected_text.to_utf8_buffer())
	assert_eq(persisted.size(), 1, "successful Quick leaves only the complete final document")
	var expected_journal: Dictionary = candidate.journal_candidate.duplicate(true)
	expected_journal.erase("candidate_kind")
	var journal: Dictionary = _manager._journal.capture_state().value.backup
	assert_eq(journal, expected_journal, "the prepared capture becomes the exact committed journal")
	assert_false(port.is_quick_condition_current(prepared.value.condition))
	assert_true(_manager._backup_actions.is_empty())
	assert_true(port._pending.is_empty())
	assert_eq(port.commit_action(token).code, &"stale_backup_action")
	assert_eq(_manager.commit_backup_action(token).code, &"stale_backup_action")
	assert_eq(files.snapshot_persisted(), persisted, "consumed consent cannot write again")
	assert_eq(_manager._journal.capture_state().value.backup, journal)
	return {"committed": committed, "record": prepared.value.record,
		"files": persisted, "journal": journal, "helper_calls": helper_delta,
		"strict_calls": strict_delta}

func _change_captured_money(capture: Capture) -> void:
	var inputs: Dictionary = capture.result.value.snapshot_input
	var gameplay := (inputs.gameplay as Dictionary).merged({"money": int(inputs.gameplay.money) + 1}, true)
	capture.result.value.snapshot_input = inputs.merged({"gameplay": gameplay}, true)

func test_production_modern_f5_fresh_and_replacement_match_frozen_baseline_bytes_and_journal() -> void:
	var baseline: Array = []
	for write_variant: String in ["baseline", "production"]:
		var capture := _quick_equivalence_setup(write_variant)
		var outcomes: Array = []
		for replacement: bool in [false, true]:
			if replacement: _change_captured_money(capture)
			var inputs: Dictionary = capture.result.duplicate(true)
			var persisted: Dictionary = files.snapshot_persisted()
			var journal: Dictionary = _manager._journal.capture_state()
			var prepared: Dictionary = port.prepare_quick_action("save")
			assert_true(prepared.get("ok", false), str(prepared))
			if not prepared.get("ok", false): return
			assert_false(prepared.value.confirmation_required)
			assert_eq(prepared.value.confirmation_kind, "none")
			assert_eq(prepared.value.record.state, "occupied" if replacement else "empty")
			assert_eq(files.snapshot_persisted(), persisted, "F5 preparation cannot write")
			assert_eq(_manager._journal.capture_state(), journal, "F5 preparation cannot publish a checkpoint")
			outcomes.append(_commit_quick_with_proof(prepared))
			assert_eq(capture.result, inputs, "live capture inputs stay detached")
		if write_variant == "baseline": baseline = outcomes
		else: assert_eq(outcomes, baseline, "both modern F5 writes preserve exact public results, bytes and journal")

func test_production_modern_quick_cancel_and_load_consent_stay_single_use() -> void:
	var baseline: Dictionary = {}
	for write_variant: String in ["baseline", "production"]:
		var capture := _quick_equivalence_setup(write_variant)
		var persisted: Dictionary = files.snapshot_persisted()
		var journal: Dictionary = _manager._journal.capture_state()
		var canceled: Dictionary = port.prepare_quick_action("save")
		assert_true(canceled.get("ok", false), str(canceled))
		if not canceled.get("ok", false): return
		port.cancel_action(canceled.value.token)
		assert_eq(port.commit_action(canceled.value.token).code, &"stale_backup_action")
		assert_eq(_manager.commit_backup_action(canceled.value.token).code, &"stale_backup_action")
		assert_eq(_manager.helper_calls, 0, "canceling a prepared F5 never calls the writer")
		assert_eq(files.snapshot_persisted(), persisted)
		assert_eq(_manager._journal.capture_state(), journal)
		var saved := _commit_quick_with_proof(port.prepare_quick_action("save"))
		if saved.is_empty(): return
		var helper_before: int = _manager.helper_calls
		var load_results: Array = []
		for accept: bool in [false, true]:
			var prepared: Dictionary = port.prepare_quick_action("load")
			assert_true(prepared.get("ok", false), str(prepared))
			if not prepared.get("ok", false): return
			assert_true(prepared.value.confirmation_required)
			assert_eq(prepared.value.confirmation_kind, "replace_progress")
			assert_eq(_manager.restore_commits, 0, "preparing or canceling consent cannot restore")
			if not accept: port.cancel_action(prepared.value.token)
			var committed: Dictionary = port.commit_action(prepared.value.token)
			assert_eq(committed.get("ok", false), accept)
			load_results.append(committed)
			assert_eq(port.commit_action(prepared.value.token).code, &"stale_backup_action")
			assert_eq(_manager.commit_backup_action(prepared.value.token).code, &"stale_backup_action")
		assert_eq(_manager.restore_commits, 1)
		assert_eq(_manager.helper_calls, helper_before, "Quick Load never invokes the write-only helper")
		assert_eq(files.snapshot_persisted(), saved.files)
		assert_eq(_manager._journal.capture_state().value.backup, saved.journal)
		assert_true(_manager._backup_actions.is_empty())
		assert_true(port._pending.is_empty())
		var result := {"saved": saved, "loads": load_results, "capture": capture.result,
			"restores": _manager.restore_commits}
		if write_variant == "baseline": baseline = result
		else: assert_eq(result, baseline)

func _quick_stale_receipt(write_variant: String, changed: String) -> Dictionary:
	var capture := _quick_equivalence_setup(write_variant)
	var prepared: Dictionary = port.prepare_quick_action("save")
	assert_true(prepared.get("ok", false), str(prepared))
	if not prepared.get("ok", false): return {}
	match changed:
		"stable": _advance_source()
		"capture": _change_captured_money(capture)
		"target": files._persisted["memory/quick-actions/quicksave.json"] = "external replacement".to_utf8_buffer()
	var persisted: Dictionary = files.snapshot_persisted()
	var journal: Dictionary = _manager._journal.capture_state()
	assert_false(port.is_quick_condition_current(prepared.value.condition), changed)
	var committed: Dictionary = port.commit_action(prepared.value.token)
	assert_false(committed.get("ok", false), changed)
	assert_eq(committed.status_key, "unavailable")
	assert_eq(_manager.helper_calls, 0, "stale " + changed + " refuses before entering the write helper")
	assert_true(_manager.validation_texts.is_empty())
	assert_true(_manager._backup_actions.is_empty())
	assert_true(port._pending.is_empty())
	assert_eq(port.commit_action(prepared.value.token).code, &"stale_backup_action")
	assert_eq(_manager.commit_backup_action(prepared.value.token).code, &"stale_backup_action")
	assert_eq(files.snapshot_persisted(), persisted)
	assert_eq(_manager._journal.capture_state(), journal)
	assert_false(_manager._pending_deferred_save)
	# Quick conditions intentionally bind each owner instance; compare the public
	# refusal and preserved state, never another owner's opaque signature.
	return {"code": committed.code, "status_key": committed.status_key,
		"files": persisted, "journal": journal}

func test_production_modern_f5_stale_checkpoint_refusal_matches_frozen_baseline() -> void:
	var baseline := _quick_stale_receipt("baseline", "stable")
	assert_eq(_quick_stale_receipt("production", "stable"), baseline)

func test_production_modern_f5_stale_capture_refusal_matches_frozen_baseline() -> void:
	var baseline := _quick_stale_receipt("baseline", "capture")
	assert_eq(_quick_stale_receipt("production", "capture"), baseline)

func test_production_modern_f5_stale_target_refusal_matches_frozen_baseline() -> void:
	var baseline := _quick_stale_receipt("baseline", "target")
	assert_eq(_quick_stale_receipt("production", "target"), baseline)

func test_save_confirmation_rechecks_receipts_and_other_fields_before_writing() -> void:
	var capture := _scene_capture()
	var snapshot: Dictionary = capture.result.value.snapshot_input
	var receipts := {"event": {"count": 1}}
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(receipts)
	snapshot.command_receipts = receipts
	assert_true(_manager.configure_backup_capture_provider(func() -> Dictionary: return capture.result).ok)
	var before: Dictionary = files.snapshot_persisted()
	for change_receipts: bool in [false, true]:
		var prepared: Dictionary = _manager.prepare_backup_action("save", "slot:1")
		assert_true(prepared.ok, str(prepared))
		if not prepared.ok: return
		assert_eq(_manager._backup_actions[prepared.value.token].capture_hash, CANONICAL.sha256(capture.result.value))
		if change_receipts:
			var replacement := {"event": {"count": 2}}
			preload("res://scripts/domain/ReadOnlyData.gd").freeze(replacement)
			snapshot.command_receipts = replacement
		else:
			capture.result.value.audio_context = {"changed": true}
		assert_eq(_manager.commit_backup_action(prepared.value.token).code, &"stale_backup_source")
		assert_eq(files.snapshot_persisted(), before)
		capture.result.value.audio_context = {}

func test_capture_hash_preserves_canonical_fallback_for_mutable_children_and_other_fields() -> void:
	var amounts := [1]
	var receipts := {"amounts": amounts}
	receipts.make_read_only()
	var inputs := {"snapshot_input": {"command_receipts": receipts}}
	assert_eq(_manager._backup_capture_hash(inputs), CANONICAL.sha256(inputs))
	amounts[0] = Vector2.ZERO
	assert_eq(_manager._backup_capture_hash(inputs), "")
	amounts[0] = 1.0
	assert_eq(_manager._backup_capture_hash(inputs), CANONICAL.sha256(inputs))
	amounts.make_read_only()
	assert_eq(_manager._backup_capture_hash(inputs), CANONICAL.sha256(inputs))
	var native_receipts := {"key": "value"}
	native_receipts.make_read_only()
	inputs.snapshot_input.command_receipts = native_receipts
	assert_eq(_manager._backup_capture_hash(inputs), CANONICAL.sha256(inputs))
	inputs.other = 1.0
	assert_eq(_manager._backup_capture_hash(inputs), CANONICAL.sha256(inputs))
	inputs.other = Vector2.ZERO
	assert_eq(_manager._backup_capture_hash(inputs), "")

func test_quick_load_refusal_keeps_the_inspected_condition_and_public_status() -> void:
	for sample in [['{"schema_version":999}', "unavailable"], ["invalid", "unreadable"]]:
		files._persisted["memory/quick-actions/quicksave.json"] = sample[0].to_utf8_buffer()
		var before: int = files.operation_count()
		var capability: Dictionary = port.get_quick_capability("load")
		assert_false(capability.value.enabled)
		var inspected: int = files.operation_count()
		assert_gt(inspected, before)
		var refused: Dictionary = port.prepare_quick_action("load")
		assert_eq(files.operation_count() - inspected, inspected - before, "refusal uses the same inspection")
		assert_false(refused.ok)
		assert_eq(refused.status_key, sample[1])
		assert_eq(refused.condition, capability.value.condition)
		assert_true(port.is_quick_condition_current(refused.condition))
		assert_true(port._pending.is_empty())
	assert_eq(_manager.restore_prepares, 0)
	assert_true(_manager._backup_actions.is_empty())

class ChangingQuickFile extends "res://tests/support/FakeFileOps.gd":
	var reads := 0
	func read_bytes(path: String) -> Dictionary:
		reads += 1
		if reads == 2:
			return super.read_bytes(path)
		return {"ok": true, "value": '{"schema_version":999}'.to_utf8_buffer()}

func test_quick_capability_binds_the_inspected_record_and_rechecks_for_replacement() -> void:
	_save_quick()
	var changing := ChangingQuickFile.new(files.snapshot_persisted())
	storage._file_ops = changing
	var result: Dictionary = port.get_quick_capability("load")
	assert_false(result.value.enabled, "a transient readable replacement cannot enable the incompatible save")
	assert_eq(result.value.status_key, "unavailable")
	assert_eq(changing.reads, 2, "inspect once and independently recheck the raw revision")
	assert_eq(_manager.restore_prepares, 0)
	assert_true(_manager._backup_actions.is_empty())
