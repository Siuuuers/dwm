class_name SaveManagerCheckpointPort
extends RefCounted


const RUN_SNAPSHOT_SCHEMA := preload("res://scripts/domain/run/RunSnapshotSchema.gd")
const SAVE_DOCUMENT_SCHEMA := preload("res://scripts/infrastructure/save/SaveDocumentSchema.gd")
const STRICT_JSON := preload("res://scripts/validation/StrictJson.gd")
const CANONICAL_JSON := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const PROJECTOR := preload("res://scripts/application/transaction/FatalDiagnosticProjector.gd")

const GATE_METHODS: Array[String] = [
	"acquire", "release", "guard_external", "is_active", "get_active_owner",
	"is_internal_owner_active", "latch_fatal", "is_fatal_latched",
]
const CHECKPOINT_INPUT_KEYS: Array[String] = [
	"active_app_id", "audio_context", "content_version", "dialogic_checkpoint",
	"route_id", "snapshot_input",
]
const DISK_WRITES := [
	{"kind": &"none", "reason": &"stage"},
	{"kind": &"autosave", "reason": &"day_start"},
	{"kind": &"autosave", "reason": &"ending"},
	{"kind": &"autosave", "reason": &"pre_board"},
	{"kind": &"autosave", "reason": &"automatic"},
]
const AUTOSAVE_RELATIVE_PATH := "autosave.json"
const SPLICE_SENTINEL_CURRENT := "\u0001dwm-splice-current\u0001"
const SPLICE_SENTINEL_JOURNAL := "\u0001dwm-splice-journal-%d\u0001"

var _gate: Object = null
var _save_manager: Object = null
var _desktop_context_provider: Object = null
var _profile_text_validator_calls := 0
var _profile_text_validator_us := 0
var _prepared_text_validations: Dictionary = {}
var _prepared_validation_checkpoint := ""
var _prepared_validation_frame := -1
const PROVEN_DOCUMENT_LIMIT := 3
var _proven_document_texts: Array[String] = []



func configure_desktop_context_provider(provider: Object) -> Dictionary:
	_clear_prepared_text_validation()
	if provider == null or not provider.has_method("capture_persistent_state"):
		return _fail(&"invalid_desktop_context_provider", "provider must expose capture_persistent_state")
	if _desktop_context_provider != null:
		if provider == _desktop_context_provider:
			return {"ok": true, "code": &"ok", "value": {"already_configured": true}, "receipt": {}}
		return _fail(&"desktop_provider_already_configured", "a desktop context provider is already configured")
	_desktop_context_provider = provider
	return {"ok": true, "code": &"ok",
		"value": {"provider_instance_id": _desktop_context_provider.get_instance_id()}, "receipt": {}}

func _init(save_manager: Object = null) -> void:
	_save_manager = save_manager

func configure_fatal_latch(gate: Object) -> Dictionary:
	_clear_prepared_text_validation()
	_forget_proven_documents()
	if gate == null or not gate.has_signal("capability_changed") or not _has_all_methods(gate):
		return {"ok": false, "code": &"invalid_mutation_gate", "message": "gate contract incomplete"}
	if _gate != null:
		if gate == _gate:
			return {"ok": true, "code": &"ok",
				"value": {"gate_instance_id": _gate.get_instance_id(), "already_configured": true},
				"receipt": {}}
		return {"ok": false, "code": &"mutation_gate_already_configured", "message": ""}
	_gate = gate
	if _gate.has_signal("transaction_released"):
		_gate.connect("transaction_released", _clear_prepared_text_validation)
	_gate.connect("capability_changed", _on_validation_capability_changed)
	return {"ok": true, "code": &"ok",
		"value": {"gate_instance_id": _gate.get_instance_id(), "already_configured": false},
		"receipt": {}}

func preview_checkpoint_id(run_id: String) -> Dictionary:
	var readiness := _readiness()
	if not readiness.is_empty():
		return readiness
	if run_id.is_empty():
		return _fail(&"invalid_run_id", "run_id must be nonempty")
	var peeked: Dictionary = _journal().peek_next_sequence(run_id)
	if not peeked.get("ok", false):
		return peeked
	return {"ok": true, "code": &"ok",
		"value": {"checkpoint_id": "%s:%d" % [run_id, int(peeked["value"]["checkpoint_sequence"])]},
		"receipt": {}}

func capture() -> Dictionary:
	var readiness := _readiness()
	if not readiness.is_empty():
		return readiness
	var captured: Dictionary = _journal().capture_state()
	return {"ok": true, "code": &"ok", "value": {"backup": captured["value"]["backup"]}}

func prepare(checkpoint_inputs: Dictionary, checkpoint_kind: StringName, disk_write: Dictionary) -> Dictionary:
	_clear_prepared_text_validation()
	var profile := {}
	var tick := 0
	if OS.get_environment("DWM_CHECKPOINT_PROFILE") == "1":
		_profile_text_validator_calls = 0
		_profile_text_validator_us = 0
		tick = Time.get_ticks_usec()
		profile = {"scope": "save_checkpoint_prepare", "checkpoint_kind": str(checkpoint_kind),
			"autosave": str(disk_write.get("kind", "")) == "autosave", "_started_us": tick,
			"diagnostics_version": 2}
	var readiness := _readiness()
	if not readiness.is_empty():
		return readiness
	if checkpoint_inputs.size() != CHECKPOINT_INPUT_KEYS.size() or not checkpoint_inputs.has_all(CHECKPOINT_INPUT_KEYS):
		var keys := checkpoint_inputs.keys()
		keys.sort()
		return _fail(&"invalid_checkpoint_inputs", "unexpected input keys: " + str(keys))
	if disk_write not in DISK_WRITES:
		return _fail(&"invalid_disk_write", str(disk_write))
	var snapshot_input: Variant = checkpoint_inputs["snapshot_input"]
	if typeof(snapshot_input) != TYPE_DICTIONARY \
			or typeof((snapshot_input as Dictionary).get("lifecycle")) != TYPE_DICTIONARY:
		return _fail(&"invalid_checkpoint_inputs", "snapshot_input.lifecycle is required")
	var run_id := str((snapshot_input["lifecycle"] as Dictionary).get("run_id", ""))
	var peeked: Dictionary = _journal().peek_next_sequence(run_id)
	if not peeked.get("ok", false):
		return peeked
	var active_app_id: Variant = checkpoint_inputs["active_app_id"]
	tick = _profile_phase(profile, "view_capture_us", tick)
	snapshot_input = _normalize_json_string_types(snapshot_input)
	var built: Dictionary = RUN_SNAPSHOT_SCHEMA.build(
		snapshot_input, checkpoint_inputs["dialogic_checkpoint"],
		str(checkpoint_inputs["route_id"]), active_app_id,
		checkpoint_inputs["audio_context"], int(checkpoint_inputs["content_version"]),
		int(peeked["value"]["checkpoint_sequence"]))
	tick = _profile_phase(profile, "run_snapshot_build_us", tick)
	if not built.get("ok", false):
		return _profile_result(profile, built)
	var prepared_record: Dictionary = _journal().prepare_record(built["value"]["snapshot"], checkpoint_kind,
		built["value"]["snapshot"])
	tick = _profile_phase(profile, "journal_prepare_us", tick)
	if not prepared_record.get("ok", false):
		return _profile_result(profile, prepared_record)
	var journal_candidate: Dictionary = prepared_record["value"]["candidate"]
	var checkpoint_id := str(built["value"]["snapshot"]["checkpoint_id"])
	var candidate := {
		"journal_candidate": journal_candidate,
		"checkpoint_id": checkpoint_id,
		"autosave_document": null,
		"storage_backup": null,
	}
	var validated_texts := {}
	if str(disk_write["kind"]) == "autosave":
		var reason := str(disk_write["reason"])
		var sub_tick := Time.get_ticks_usec() if not profile.is_empty() else 0
		var document: Dictionary = SAVE_DOCUMENT_SCHEMA.build(
			&"autosave", null, StringName(reason), journal_candidate["current"], journal_candidate["earlier"],
			{}, profile)
		_profile_phase(profile, "document_schema_build_us", sub_tick)
		tick = _profile_phase(profile, "document_build_us", tick)
		if not document.get("ok", false):
			return _profile_result(profile, document)
		candidate["autosave_document"] = document["value"]
		var backup := _capture_storage_backup(AUTOSAVE_RELATIVE_PATH, validated_texts)
		tick = _profile_phase(profile, "backup_us", tick)
		if not backup.get("ok", false):
			return _profile_result(profile, backup)
		candidate["storage_backup"] = backup["value"]
	_prepared_text_validations = validated_texts
	_prepared_validation_checkpoint = checkpoint_id
	_prepared_validation_frame = Engine.get_process_frames()
	return _profile_result(profile, {"ok": true, "code": &"ok",
		"value": {"candidate": candidate, "checkpoint_id": checkpoint_id}})

func commit(candidate: Dictionary) -> Dictionary:
	var validated_texts := _take_prepared_text_validation(candidate)
	var readiness := _readiness()
	if not readiness.is_empty():
		return readiness.merged({"checkpoint_untouched": true})
	if typeof(candidate.get("journal_candidate")) != TYPE_DICTIONARY:
		return _fail(&"invalid_candidate", "candidate was not issued by this port").merged({"checkpoint_untouched": true})
	var profile := {}
	var tick := 0
	if OS.get_environment("DWM_CHECKPOINT_PROFILE") == "1":
		tick = Time.get_ticks_usec()
		var history: Variant = candidate["journal_candidate"].get("earlier")
		profile = {"scope": "save_checkpoint", "checkpoint_id": str(candidate.get("checkpoint_id", "")),
			"autosave": candidate.get("autosave_document") != null,
			"history_bundles": history.size() if history is Array else -1, "_started_us": tick,
			"diagnostics_version": 2}
	var proven_current_text := ""
	var proven_current_document: Dictionary = {}
	var written_history: Array = []
	var written_document_text := ""
	var writes_autosave := candidate.get("autosave_document") != null
	if writes_autosave:
		var flushed: Dictionary = _save_manager.flush_profile_reading_history()
		if not flushed.ok: return _profile_result(profile, flushed.merged({"checkpoint_untouched": true}))
		var autosave_document: Variant = candidate["autosave_document"]
		var document_text := ""
		var proven_journal: Array = []
		var proven_documents: Array = []
		var spliced := false
		if typeof(autosave_document) == TYPE_DICTIONARY \
				and typeof((autosave_document as Dictionary).get("current_snapshot")) == TYPE_DICTIONARY:
			var current_emitted: Dictionary = CANONICAL_JSON.stringify(
				(autosave_document as Dictionary)["current_snapshot"])
			if current_emitted.get("ok", false):
				proven_current_text = str(current_emitted["value"])
				document_text = _splice_autosave_text(autosave_document as Dictionary, proven_current_text,
					proven_journal, proven_documents)
				spliced = not document_text.is_empty()
		tick = _profile_phase(profile, "stringify_us", tick)
		if document_text.is_empty():
			proven_journal.clear()
			proven_documents.clear()
			var canonical: Dictionary = CANONICAL_JSON.stringify(autosave_document)
			if not canonical.get("ok", false):
				return _profile_result(profile, _fail(&"canonical_serialization_failed", "").merged({"checkpoint_untouched": true}))
			document_text = str(canonical["value"])
			if proven_current_text != "" and document_text.find(proven_current_text) < 0:
				proven_current_text = ""
		tick = _profile_phase(profile, "splice_us", tick)
		if not profile.is_empty():
			profile["document_bytes"] = document_text.to_utf8_buffer().size() + 1
			profile["journal_spliced"] = spliced
			tick = Time.get_ticks_usec()
		var outgoing_text := document_text + "\n"
		var sub_tick := Time.get_ticks_usec() if not profile.is_empty() else 0
		var outgoing_proven := false
		var normalized: Variant = _normalize_outgoing_document(candidate["autosave_document"], spliced)
		sub_tick = _profile_phase(profile, "outgoing_normalize_us", sub_tick)
		if normalized is Dictionary:
			var checked := {}
			if spliced:
				checked = SAVE_DOCUMENT_SCHEMA._validate_outgoing_document_proofs(
					normalized, proven_journal, proven_documents, profile)
			else:
				checked = SAVE_DOCUMENT_SCHEMA.validate(normalized, profile)
			sub_tick = _profile_phase(profile, "outgoing_validate_us", sub_tick)
			if not profile.is_empty(): profile["outgoing_validation_ok"] = bool(checked.get("ok", false))
			if checked.get("ok", false):
				outgoing_proven = true
				validated_texts[outgoing_text] = true
				var checked_current: Dictionary = checked["value"]["candidate"]["current_snapshot"]
				if CANONICAL_JSON._deep_same(normalized["current_snapshot"], checked_current):
					proven_current_document = checked_current
				if not spliced:
					written_history = checked["value"]["candidate"]["recovery_journal"]
					written_document_text = document_text
			_profile_phase(profile, "outgoing_history_capture_us", sub_tick)
		if not outgoing_proven:
			var checked_text := _document_text_validator(outgoing_text)
			if not checked_text.get("ok", false) or not checked_text.get("value") is Dictionary:
				return _profile_result(profile, {"ok": false, "code": &"outgoing_validation_failed",
					"message": str(checked_text.get("message", "Outgoing document rejected")), "fatal": false, "checkpoint_untouched": true})
			validated_texts[outgoing_text] = true
		tick = _profile_phase(profile, "outgoing_schema_us", tick)
		var witness := _witness_document_text_validator.bind(validated_texts)
		var written: Dictionary = _storage().write_atomic(
			AUTOSAVE_RELATIVE_PATH, outgoing_text, witness)
		tick = _profile_phase(profile, "write_atomic_us", tick)
		if not written.get("ok", false):
			return _profile_result(profile, written)
		var re_read: Dictionary = _storage().read_text(AUTOSAVE_RELATIVE_PATH)
		tick = _profile_phase(profile, "reread_us", tick)
		if not re_read.get("ok", false):
			return _profile_result(profile, re_read)
		var reread_text := str(re_read["value"])
		var validated: Dictionary = witness.call(reread_text)
		var valid: bool = reread_text == outgoing_text and validated.get("ok", false)
		tick = _profile_phase(profile, "reread_validate_us", tick)
		if not valid:
			return _profile_result(profile, _fail(&"reread_mismatch", AUTOSAVE_RELATIVE_PATH))
	var committed: Dictionary = _journal().commit_prepared(candidate["journal_candidate"])
	tick = _profile_phase(profile, "journal_us", tick)
	if not committed.get("ok", false):
		return _profile_result(profile, committed if writes_autosave else committed.merged({"checkpoint_untouched": true}))
	var proof_tick := Time.get_ticks_usec() if not profile.is_empty() else 0
	var current_matches := proven_current_text != "" and CANONICAL_JSON._deep_same(
			(candidate["journal_candidate"] as Dictionary)["current"],
			(candidate["autosave_document"] as Dictionary)["current_snapshot"])
	proof_tick = _profile_phase(profile, "journal_current_compare_us", proof_tick)
	if not profile.is_empty():
		profile["journal_current_proof_available"] = proven_current_text != ""
		profile["journal_current_proof_matches"] = current_matches
		profile["journal_current_learn_attempts"] = 0
		profile["journal_current_learn_successes"] = 0
	if current_matches:
		var learned: bool = _journal().remember_committed_bundle_text(
			str(committed["value"]["checkpoint_id"]), proven_current_text,
			proven_current_document)
		_profile_count(profile, "journal_current_learn_attempts")
		if learned: _profile_count(profile, "journal_current_learn_successes")
	proof_tick = _profile_phase(profile, "journal_current_remember_us", proof_tick)
	_remember_written_history(written_history, written_document_text, profile)
	_profile_phase(profile, "journal_history_learning_us", proof_tick)
	tick = _profile_phase(profile, "journal_proof_us", tick)
	_remember_proven_documents(validated_texts)
	_profile_phase(profile, "document_proof_remember_us", tick)
	return _profile_result(profile, {"ok": true, "code": &"ok",
		"value": {"checkpoint_id": str(committed["value"]["checkpoint_id"])}})


func _remember_written_history(bundles: Array, document_text: String,
		profile: Dictionary = {}) -> void:
	if not profile.is_empty():
		profile["history_proof_entries"] = bundles.size()
		for field: String in ["history_proof_hits", "history_proof_misses", "history_proof_skipped",
				"history_proof_emit_failures", "history_proof_region_misses", "history_proof_learn_attempts",
				"history_proof_learn_successes", "history_proof_lookup_us", "history_proof_emit_us",
				"history_proof_region_us", "history_proof_remember_us"]:
			profile[field] = 0
	var region_cursor := 0
	for value: Variant in bundles:
		if value is not Dictionary or value.get("snapshot") is not Dictionary:
			_profile_count(profile, "history_proof_skipped")
			continue
		var bundle: Dictionary = value
		var checkpoint_id := str((bundle["snapshot"] as Dictionary).get("checkpoint_id", ""))
		var sub_tick := Time.get_ticks_usec() if not profile.is_empty() else 0
		var proven: bool = not _journal().get_retained_bundle_text(checkpoint_id).is_empty() \
				and not _journal().get_retained_bundle_document(checkpoint_id).is_empty()
		sub_tick = _profile_accumulate_phase(profile, "history_proof_lookup_us", sub_tick)
		if proven:
			_profile_count(profile, "history_proof_hits")
			continue
		_profile_count(profile, "history_proof_misses")
		var emitted: Dictionary = CANONICAL_JSON.stringify(bundle)
		sub_tick = _profile_accumulate_phase(profile, "history_proof_emit_us", sub_tick)
		if not emitted.get("ok", false):
			_profile_count(profile, "history_proof_emit_failures")
			continue
		var text := str(emitted["value"])
		var region_at := document_text.find(text, region_cursor)
		if region_at < 0 and region_cursor > 0:
			region_at = document_text.find(text)
		var region_present := region_at >= 0
		if region_present:
			region_cursor = region_at + text.length()
		sub_tick = _profile_accumulate_phase(profile, "history_proof_region_us", sub_tick)
		if region_present:
			var learned: bool = _journal().remember_written_retained_bundle(checkpoint_id, text, bundle)
			_profile_accumulate_phase(profile, "history_proof_remember_us", sub_tick)
			_profile_count(profile, "history_proof_learn_attempts")
			if learned: _profile_count(profile, "history_proof_learn_successes")
		else:
			_profile_count(profile, "history_proof_region_misses")


func _splice_autosave_text(document: Dictionary, current_text: String,
		proven_journal: Array = [], proven_documents: Array = []) -> String:
	var earlier: Variant = document.get("recovery_journal")
	if typeof(earlier) != TYPE_ARRAY:
		return ""
	var replacements: Array = [[SPLICE_SENTINEL_CURRENT, current_text]]
	var sentinels: Array = []
	for index: int in range((earlier as Array).size()):
		var bundle: Variant = (earlier as Array)[index]
		if typeof(bundle) != TYPE_DICTIONARY \
				or typeof((bundle as Dictionary).get("snapshot")) != TYPE_DICTIONARY:
			return ""
		var checkpoint_id := str(((bundle as Dictionary)["snapshot"] as Dictionary).get("checkpoint_id", ""))
		var remembered: String = _journal().get_retained_bundle_text(checkpoint_id)
		if remembered.is_empty():
			return ""
		var retained: Dictionary = _journal().get_retained_bundle(checkpoint_id)
		if retained.is_empty():
			return ""
		proven_journal.append(retained)
		proven_documents.append(_journal().get_retained_bundle_document(checkpoint_id))
		var sentinel: String = SPLICE_SENTINEL_JOURNAL % index
		sentinels.append(sentinel)
		replacements.append([sentinel, remembered])
	var envelope := document.duplicate()
	envelope["current_snapshot"] = SPLICE_SENTINEL_CURRENT
	envelope["recovery_journal"] = sentinels
	var emitted: Dictionary = CANONICAL_JSON.stringify(envelope)
	if not emitted.get("ok", false):
		return ""
	var envelope_text := str(emitted["value"])
	var spans: Array = []
	for replacement: Array in replacements:
		var token_emitted: Dictionary = CANONICAL_JSON.stringify(replacement[0])
		if not token_emitted.get("ok", false):
			return ""
		var token := str(token_emitted["value"])
		var at := envelope_text.find(token)
		if at < 0 or envelope_text.find(token, at + 1) >= 0:
			return ""
		spans.append([at, at + token.length(), str(replacement[1])])
	spans.sort_custom(func(left: Array, right: Array) -> bool: return int(left[0]) < int(right[0]))
	var parts := PackedStringArray()
	var cursor := 0
	for span: Array in spans:
		parts.append(envelope_text.substr(cursor, int(span[0]) - cursor))
		parts.append(str(span[2]))
		cursor = int(span[1])
	parts.append(envelope_text.substr(cursor))
	return "".join(parts)


static func _profile_phase(profile: Dictionary, phase: String, started_us: int) -> int:
	if profile.is_empty(): return 0
	var now := Time.get_ticks_usec()
	profile[phase] = now - started_us
	return now

static func _profile_accumulate_phase(profile: Dictionary, phase: String, started_us: int) -> int:
	if profile.is_empty(): return 0
	var now := Time.get_ticks_usec()
	profile[phase] = int(profile.get(phase, 0)) + now - started_us
	return now


static func _profile_count(profile: Dictionary, field: String) -> void:
	if not profile.is_empty(): profile[field] = int(profile.get(field, 0)) + 1


func _profile_result(profile: Dictionary, result: Dictionary) -> Dictionary:
	if not profile.is_empty():
		profile["elapsed_us"] = Time.get_ticks_usec() - int(profile["_started_us"])
		profile.erase("_started_us")
		profile["ok"] = bool(result.get("ok", false))
		profile["text_validator_calls_since_prepare"] = _profile_text_validator_calls
		profile["text_validator_us_since_prepare"] = _profile_text_validator_us
		if not profile["ok"]: profile["code"] = str(result.get("code", ""))
		print("DWM_CHECKPOINT_PROFILE " + JSON.stringify(profile))
	return result

func rollback(backup: Dictionary) -> Dictionary:
	_clear_prepared_text_validation()
	_forget_proven_documents()
	var readiness := _readiness()
	if not readiness.is_empty():
		return readiness
	var attempts: Array = []
	var journal_backup: Variant = backup.get("journal_backup", backup)
	var journal_restored: Dictionary = _journal().restore_state(journal_backup)
	attempts.append({"owner_id": "checkpoint_journal", "operation": "restore_state", "result": journal_restored})
	var storage_descriptor: Variant = backup.get("storage_backup")
	var storage_ok := true
	if typeof(storage_descriptor) == TYPE_DICTIONARY:
		var descriptor := storage_descriptor as Dictionary
		var relative_path := str(descriptor.get("relative_path", AUTOSAVE_RELATIVE_PATH))
		var storage_result: Dictionary
		var witness := _witness_document_text_validator.bind({}, true)
		if bool(descriptor.get("existed", false)):
			storage_result = _storage().write_atomic(
				relative_path, str(descriptor.get("validated_text", "")), witness)
		else:
			storage_result = _storage().reconcile(relative_path, witness)
			if storage_result.get("ok", false):
				storage_result = _storage().remove(relative_path)
		attempts.append({"owner_id": "save_storage", "operation": "rollback", "result": storage_result})
		storage_ok = storage_result.get("ok", false)
	if journal_restored.get("ok", false) and storage_ok:
		return {"ok": true, "code": &"ok"}
	return _fatal_rollback("rollback", str((journal_backup as Dictionary).get("run_id", "")), attempts)

static func _normalize_outgoing_document(value: Variant, spliced: bool) -> Variant:
	if spliced and value is Dictionary and value.get("schema_version") != SAVE_DOCUMENT_SCHEMA.SCENE_DOCUMENT_VERSION \
			and value.get("recovery_journal") is Array:
		var envelope: Dictionary = value.duplicate()
		envelope["recovery_journal"] = []
		return _normalize_json_string_types(envelope)
	return _normalize_json_string_types(value)


static func _normalize_json_string_types(value: Variant) -> Variant:
	return CANONICAL_JSON.normalize_engine_values(value)


func _fatal_rollback(phase: String, run_id: String, raw_diagnostics: Array) -> Dictionary:
	var diagnostics: Array = []
	for diagnostic: Dictionary in raw_diagnostics:
		var result: Variant = diagnostic.get("result")
		if result is Dictionary and typeof(result.get("ok")) == TYPE_BOOL and not result.ok:
			diagnostic = diagnostic.merged({"result": {"message": "", "details": {}}.merged(result, true)}, true)
		diagnostics.append(diagnostic)
	var already_retained := false
	for diagnostic: Dictionary in diagnostics:
		if str((diagnostic.get("result", {}) as Dictionary).get("code", "")) == "APPLICATION_FATAL":
			already_retained = true
	if not already_retained and not _gate.is_fatal_latched():
		var failure: Dictionary = PROJECTOR.failure_for_recovery(
			"save_checkpoint", phase, "fatal_rollback_failed",
			{"run_id": run_id, "relative_path": AUTOSAVE_RELATIVE_PATH},
			diagnostics)
		_gate.latch_fatal(failure)
	return _gate.guard_external(&"save_checkpoint_recovery")

func _capture_storage_backup(relative_path: String, validated_texts: Dictionary) -> Dictionary:
	var existed: bool = _storage().exists(relative_path)
	var descriptor := {
		"relative_path": relative_path,
		"existed": existed,
		"validated_text": null,
		"sha256": null,
	}
	if existed:
		var read: Dictionary = _storage().read_text(relative_path)
		if not read.get("ok", false):
			if str(read.get("code", "")) != "reconcile_required":
				return read
			var lease_missing := str(read.get("reason", "")) == "lease_missing"
			var reconciled: Dictionary = _storage().reconcile(
				relative_path, _witness_document_text_validator.bind(validated_texts, true))
			if not reconciled.get("ok", false):
				return reconciled
			if not lease_missing:
				return read
			read = _storage().read_text(relative_path)
			if not read.get("ok", false):
				return read
		var text := str(read["value"])
		var validation := _cached_document_text_proof(text, validated_texts)
		if not validation.get("ok", false):
			return validation
		descriptor["validated_text"] = text
		descriptor["sha256"] = text.sha256_text()
	return {"ok": true, "code": &"ok", "value": descriptor}

func _clear_prepared_text_validation() -> void:
	_prepared_text_validations = {}
	_prepared_validation_checkpoint = ""
	_prepared_validation_frame = -1

func _on_validation_capability_changed(_capability: Dictionary) -> void:
	_clear_prepared_text_validation()
	_forget_proven_documents()

func _forget_proven_documents() -> void:
	_proven_document_texts = []

func _remember_proven_documents(validated_texts: Dictionary) -> void:
	for text: String in validated_texts:
		if _proven_document_texts.has(text): continue
		_proven_document_texts.append(text)
		if _proven_document_texts.size() > PROVEN_DOCUMENT_LIMIT:
			_proven_document_texts.pop_front()

func _take_prepared_text_validation(candidate: Dictionary) -> Dictionary:
	var cache := {}
	if _prepared_validation_frame == Engine.get_process_frames() \
			and str(candidate.get("checkpoint_id", "")) == _prepared_validation_checkpoint:
		cache = _prepared_text_validations
	_clear_prepared_text_validation()
	return cache

func _cached_document_text_proof(text: String, cache: Dictionary) -> Dictionary:
	if cache.has(text) or _proven_document_texts.has(text):
		return {"ok": true, "code": &"ok"}
	var result := _document_text_validator(text, true)
	if not result.get("ok", false):
		return result
	cache[text] = true
	return {"ok": true, "code": &"ok"}

func _witness_document_text_validator(text: String, cache: Dictionary, existing_source: bool = false) -> Dictionary:
	if cache.has(text) or _proven_document_texts.has(text):
		return {"ok": true, "code": &"ok", "value": {}}
	var result := _document_text_validator(text, existing_source)
	if result.get("ok", false):
		cache[text] = true
	return result

func _document_text_validator(text: String, existing_source: bool = false) -> Dictionary:
	if OS.get_environment("DWM_CHECKPOINT_PROFILE") != "1":
		return _validate_document_text(text, existing_source)
	var started_us := Time.get_ticks_usec()
	var result := _validate_document_text(text, existing_source)
	_profile_text_validator_calls += 1
	_profile_text_validator_us += Time.get_ticks_usec() - started_us
	return result


func _validate_document_text(text: String, existing_source: bool = false) -> Dictionary:
	var parsed: Dictionary = STRICT_JSON.parse_object(text)
	if not parsed.get("ok", false):
		return {"ok": false, "code": &"invalid_json", "message": "strict parse failed"}
	if existing_source and parsed.value.get("schema_version") == SAVE_DOCUMENT_SCHEMA.SCENE_DOCUMENT_VERSION:
		var admitted: Dictionary = SAVE_DOCUMENT_SCHEMA.admit_document(
			parsed.value, {"kind": "autosave", "slot_id": null})
		if not admitted.ok: return admitted
		return {"ok": true, "code": &"ok", "value": admitted.value}
	var validated: Dictionary = SAVE_DOCUMENT_SCHEMA.validate(parsed["value"])
	if not validated.get("ok", false):
		return validated
	return {"ok": true, "code": &"ok", "value": validated["value"]["candidate"]}

func _readiness() -> Dictionary:
	if _gate == null:
		return _fail(&"fatal_latch_not_configured", "")
	if _gate.is_fatal_latched():
		return _gate.guard_external(&"save_checkpoint_recovery")
	if _save_manager == null or _journal() == null or _storage() == null:
		return _fail(&"not_initialized", "SaveManagerCheckpointPort requires an initialized SaveManager")
	return {}

func _journal() -> RefCounted:
	return _save_manager._journal if _save_manager != null else null

func _storage() -> RefCounted:
	return _save_manager._storage if _save_manager != null else null

static func _has_all_methods(target: Object) -> bool:
	for method: String in GATE_METHODS:
		if not target.has_method(method):
			return false
	return true

static func _fail(code: StringName, message: String) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": {}}
