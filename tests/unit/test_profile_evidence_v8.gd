extends "res://addons/gut/test.gd"
const SCHEMA := preload("res://scripts/profile/ProfileSchema.gd")
const MANAGER := preload("res://autoload/ProfileManager.gd")
const OBSERVER := preload("res://scripts/profile/ObserverEvidence.gd")
const RULES := preload("res://scripts/domain/relationship/ProvisionalProgressionRules.gd")
const DECK := preload("res://scripts/domain/relationship/PairDeckDraw.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const OPS := preload("res://tests/support/FakeFileOps.gd")

class RejectingStorage extends "res://scripts/infrastructure/storage/JsonFileStorage.gd":
	var reject_write := false
	func _init(root_dir: String, file_ops: RefCounted) -> void: super(root_dir, file_ops)
	func write_atomic(path: String, text: String, validator: Callable, keep_backup: bool = true) -> Dictionary:
		if reject_write: return {"ok": false, "code": &"fixture_write_failed"}
		return super.write_atomic(path, text, validator, keep_backup)

func _receipt(kind: String, run_id: String = "run-a") -> Dictionary:
	var atom: Dictionary = RULES.OBSERVER_ATOMS["lavinia" if kind == "restraint" else "priscilla"]
	var receipt := {"kind": kind, "run_id": run_id, "receipt_id": run_id + ":" + kind,
		"entry_id": atom.entry_id, "line_id": atom.line_id, "presentation_atom_id": atom.presentation_atom_id,
		"comparison_key": atom.comparison_key, "playback_token": "canonical-token"}
	if kind == "capture": receipt["text_variant"] = "original"
	elif kind == "verification": receipt["capture_receipt_id"] = "run-a:capture"
	else:
		receipt["window_id"] = run_id + ":window"
		receipt["duration_ms"] = RULES.OBSERVER_WITHHOLDING_MS
		receipt["intervened"] = false
	return receipt

func _manager(storage: RefCounted = null) -> Node:
	var manager := MANAGER.new()
	autofree(manager)
	assert_true(manager.initialize(storage if storage != null else STORAGE.new("evidence-v8", OPS.new())).ok)
	return manager


func test_verification_requires_registered_capture_from_another_run() -> void:
	var captured := OBSERVER.prepare({}, _receipt("capture"))
	assert_true(captured.ok)
	assert_eq(OBSERVER.prepare(captured.value, _receipt("capture")), {"ok": true, "already_recorded": true})
	assert_false(OBSERVER.prepare(captured.value, _receipt("verification")).ok)
	var verified := OBSERVER.prepare(captured.value, _receipt("verification", "run-b"))
	assert_true(verified.ok)
	assert_eq(OBSERVER.evidence(verified.value), {"priscilla": true, "lavinia": false})
	var wrong := _receipt("verification", "run-c")
	wrong["line_id"] = "unregistered"
	assert_false(OBSERVER.prepare(captured.value, wrong).ok)
	assert_false(OBSERVER.prepare({}, _receipt("verification", "run-b")).ok)
	assert_same(verified.value["run-a:capture"], captured.value["run-a:capture"])
	assert_true(verified.value["run-a:capture"].is_read_only())

func test_restraint_needs_exact_completed_window_without_intervention() -> void:
	var receipt := _receipt("restraint")
	assert_true(OBSERVER.prepare({}, receipt).ok)
	receipt["intervened"] = true
	assert_false(OBSERVER.prepare({}, receipt).ok)
	receipt["intervened"] = false
	receipt["duration_ms"] = 1
	assert_false(OBSERVER.prepare({}, receipt).ok)
	var malformed := SCHEMA.make_defaults()
	malformed["reached_presentations"] = []
	assert_false(SCHEMA.validate(malformed).ok)

func test_profile_evidence_failed_write_retry_and_stable_reads() -> void:
	var storage := RejectingStorage.new("evidence-failure", OPS.new())
	var manager := _manager(storage)
	var before: Dictionary = manager.get_profile_snapshot()
	storage.reject_write = true
	assert_false(manager.record_observer_evidence(_receipt("capture")).ok)
	assert_eq(manager.get_profile_snapshot(), before)
	storage.reject_write = false
	assert_true(manager.record_observer_evidence(_receipt("capture")).ok)
	var revision: int = manager.get_profile_revision()
	assert_true(manager.record_observer_evidence(_receipt("capture")).ok)
	assert_eq(manager.get_profile_revision(), revision)
	var receipts: Dictionary = manager.get_observer_evidence().value.receipts
	assert_true(receipts.is_read_only())
	assert_true(receipts.values()[0].is_read_only())
	assert_true(manager.record_observer_evidence(_receipt("verification", "run-b")).ok)
	assert_eq(receipts.size(), 1)
	assert_eq(manager.get_observer_evidence().value.receipts.size(), 2)

func test_clear_gallery_preserves_observer_and_draw_but_clears_reached_signatures() -> void:
	var manager := _manager()
	var candidate: Dictionary = SCHEMA.make_defaults()
	candidate.pair_deck_draws = {"run-a": DECK.build_legacy("love_sweet").value}
	assert_true(manager.commit_prepared_profile(candidate).ok)
	assert_true(manager.record_observer_evidence(_receipt("restraint")).ok)
	var signature := {"schema_version": 1, "entry_id": "ending.alone.normal", "fields": {"ending_role": "core", "ending_form": "alone_normal"}}
	var reached: Dictionary = manager.record_reached_presentation(signature)
	assert_true(reached.ok, str(reached))
	if not reached.ok: return
	var revision: int = manager.get_profile_revision()
	assert_true(manager.record_reached_presentation(signature).ok)
	assert_eq(manager.get_profile_revision(), revision)
	assert_eq(manager.get_reached_presentations().value.records.size(), 1)
	var before: Dictionary = manager.get_profile_snapshot()
	var rewind := before.duplicate(true)
	rewind["observer_evidence"] = {}
	assert_false(manager.commit_prepared_profile(rewind).ok)
	assert_false(manager.apply_restore_silent(rewind).ok)
	assert_true(manager.reset_gallery().ok)
	assert_eq(manager.get_reached_presentations().value.records, [])
	assert_eq(manager.get_profile_snapshot().observer_evidence, before.observer_evidence)
	assert_eq(manager.get_profile_snapshot().pair_deck_draws, before.pair_deck_draws)
	assert_true(manager.reset_entire_profile().ok)
	assert_eq(manager.get_observer_evidence().value.receipts, {})
	assert_null(manager.get_pair_deck_draw("run-a").value)
