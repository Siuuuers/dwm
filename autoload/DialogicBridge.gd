extends Node

signal timeline_started(timeline_id: String, path: String)
signal timeline_finished(timeline_id: String, result: Dictionary)
signal timeline_failed(result: Dictionary)
signal ordinary_playback_failed(timeline_id: String, result: Dictionary)
signal ordinary_playback_retired(timeline_id: String)
signal entry_playback_failed(playback_token: String, entry_id: String, result: Dictionary)
signal timeline_marker_received(marker_id: String, payload: Dictionary)
signal preference_boundary_step(step_id: StringName)

signal narrative_checkpoint_committed(checkpoint: Dictionary)
signal narrative_validation_failed(result: Dictionary)
signal scene_art_changed
signal scene_transition_changed(active: bool)
signal computer_hold_changed
signal reading_session_changed
signal reading_languages_changed
signal scene_terminal_retired(admission_id: String)
signal scene_activation_confirmed(operation_id: String)
signal scene_activation_failed(operation_id: String, result: Dictionary)
signal hospital_reading_finished(command: Dictionary, result: Dictionary)
signal next_request_finished(expected_frontier: Dictionary, result: Dictionary)

const READ_ONLY := preload("res://scripts/domain/ReadOnlyData.gd")
const MISSING_DIALOGIC_MESSAGE := "Dialogic 2 addon file does not exist."

var _scene_stage_port: Object
var _scene_stage_source: Callable
var _scene_stage_context: Callable
var _scene_stage: Dictionary = {}
var _scene_stage_serial := 0
var _scene_stage_fatal := false
var _scene_stage_busy := false
var _scene_stage_phase := ""
var _scene_authority_validating := false

var _scene_transition_surface: Control
var _scene_transition_active := false
var _scene_transition_progress := 1.0
var _scene_transition_generation := 0
var _scene_transition_reduced := false
var _scene_transition_tween: Tween

func configure_scene_transition_surface(surface: Control) -> void:
	if surface == _scene_transition_surface: return
	_clear_scene_transition()
	if is_instance_valid(_scene_transition_surface):
		_scene_transition_surface.tree_exiting.disconnect(_clear_scene_transition)
	_scene_transition_surface = surface
	if surface != null: surface.tree_exiting.connect(_clear_scene_transition)

func is_scene_transition_active() -> bool:
	return _scene_transition_active

func _begin_scene_transition() -> bool:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(_scene_transition_surface) \
			or not _scene_transition_surface.is_inside_tree(): return false
	var accessibility := get_node_or_null("/root/AccessibilityManager")
	_scene_transition_reduced = accessibility != null and accessibility.should_reduce_motion()
	if not _scene_transition_reduced and not _scene_transition_surface.call("capture_source"): return false
	_scene_transition_generation += 1
	_scene_transition_active = true
	_scene_transition_progress = 0.0
	scene_transition_changed.emit(true)
	return true

func _reveal_scene_transition(generation: int) -> void:
	if generation != _scene_transition_generation or not _scene_transition_active: return
	await RenderingServer.frame_post_draw
	if generation != _scene_transition_generation or not _scene_transition_active: return
	if _scene_transition_reduced:
		_clear_scene_transition()
		return
	_scene_transition_tween = create_tween()
	_scene_transition_tween.tween_method(_set_scene_transition_progress, 0.0, 1.0, 0.25)
	_scene_transition_tween.finished.connect(_clear_scene_transition)

func _set_scene_transition_progress(progress: float) -> void:
	_scene_transition_progress = progress
	_scene_transition_surface.call("set_progress", progress)

func _clear_scene_transition() -> void:
	_scene_transition_generation += 1
	if _scene_transition_tween != null:
		_scene_transition_tween.kill()
		_scene_transition_tween = null
	if is_instance_valid(_scene_transition_surface): _scene_transition_surface.call("clear_capture")
	_scene_transition_progress = 1.0
	if not _scene_transition_active: return
	_scene_transition_active = false
	scene_transition_changed.emit(false)

func configure_scene_staging(port: Object, source_validator: Callable, context_provider: Callable) -> Dictionary:
	if _scene_stage_busy or _scene_stage_port != null or port == null or has_active_playback() or has_reading_session() \
			or not source_validator.is_valid() or not context_provider.is_valid():
		return _command_failure(&"scene_staging_configuration_invalid")
	for method: String in ["retain_scene_entry", "consume_scene_entry_ack"]:
		if not port.has_method(method): return _command_failure(&"scene_staging_configuration_invalid")
	if port.has_method("configure_scene_entry_authority"):
		_scene_stage_busy = true
		var configured: Variant = port.call("configure_scene_entry_authority", self, validate_scene_entry_authority)
		_scene_stage_busy = false
		if not configured is Dictionary or not configured.get("ok", false):
			return _command_failure(&"scene_staging_configuration_invalid")
	_scene_stage_port = port
	_scene_stage_source = source_validator
	_scene_stage_context = context_provider
	return {"ok": true}

func validate_scene_entry_authority(capability_id: String, binding: Dictionary,
		checkpoint: Dictionary, phase: String) -> Dictionary:
	if _scene_authority_validating or _scene_stage_fatal or _scene_stage.is_empty() \
			or capability_id != _scene_stage.transport.capability_id \
			or not _READING_TRAVERSAL._same(binding, _scene_stage.binding) \
			or not _READING_TRAVERSAL._same(checkpoint, _scene_stage.transport.narrative_checkpoint):
		return _command_failure(&"scene_staging_authority_invalid")
	if (phase == "retain" and (not _scene_stage_busy or _scene_stage_phase != "prepare")) \
			or (phase == "consume" and (not _scene_stage_busy or _scene_stage_phase != "commit")) \
			or (phase == "commit" and _scene_stage_busy) or phase not in ["retain", "commit", "consume"]:
		return _command_failure(&"scene_staging_authority_invalid")
	var was_busy := _scene_stage_busy
	_scene_authority_validating = true
	_scene_stage_busy = true
	var source: Variant = _scene_stage_source.call(_scene_stage.binding)
	var valid: bool = source is Dictionary and source.get("ok", false) \
		and _scene_source_current() and _scene_candidate_current()
	_scene_stage_busy = was_busy
	_scene_authority_validating = false
	return {"ok": true} if valid else _command_failure(&"scene_staging_authority_invalid")

func hold_scene_entry_source() -> Dictionary:
	if _scene_stage_busy or _scene_stage_fatal or not _scene_stage.is_empty() \
			or not has_reading_session() or _reading_session.family != "scene" \
			or _progression_phase == ProgressionPhase.NEXT_ACTIVE or not _pause_handle.is_empty() or _pause_changing \
			or not _reading_restore_pending.is_empty() or _runtime_adapter == null \
			or not _runtime_adapter.has_method("hold_scene_source"):
		return _command_failure(&"scene_staging_source_invalid")
	_scene_stage_busy = true
	var held: Dictionary = _runtime_adapter.hold_scene_source(_reading_session)
	_scene_stage_busy = false
	return held

func retire_completed_scene_passage(admission_id: String, occurrence: String) -> Dictionary:
	if not has_reading_session():
		_publish_scene_terminal_retirement(admission_id)
		return {"ok": true}
	if _reading_session.family != "scene" or _reading_session.scene_occurrence != occurrence:
		return _command_failure(&"scene_terminal_source_changed")
	if not _active_entry.is_empty():
		var retired := abort_current_entry(&"scene_terminal_admitted")
		if not retired.ok: return retired
	retire_reading_session()
	_publish_scene_terminal_retirement(admission_id)
	return {"ok": true}


func _publish_scene_terminal_retirement(admission_id: String) -> void:
	if _runtime_adapter != null and _runtime_adapter.has_active_playback():
		await _runtime_adapter.timeline_ended_signal
	scene_terminal_retired.emit(admission_id)


func prepare_day_entry(entry_id: String, context: Dictionary) -> Dictionary:
	if _scene_stage_busy: return _command_failure(&"scene_staging_busy")
	_scene_stage_busy = true
	_scene_stage_phase = "prepare"
	var result := _prepare_scene_entry(entry_id, context)
	_scene_stage_phase = ""
	_scene_stage_busy = false
	return result

static func _build_current_scene_initial_checkpoint(scene: Dictionary, bundle: Dictionary) -> Dictionary:
	var entry_id: String = str(scene.get("entry_id", ""))
	var occurrence: String = str(scene.get("active_occurrence_id", ""))
	if entry_id.is_empty() or occurrence.is_empty() or scene.get("return_to") != null:
		return {"ok": false, "code": &"scene_initial_target_invalid"}
	var target := {}
	for row: Dictionary in bundle.targets:
		if row.target.entry_id == entry_id and row.target.kind == "scene": target = row.target
	if target.is_empty():
		return {"ok": false, "code": &"scene_initial_target_invalid"}
	var path := _ENTRY_MANIFEST.scene_timeline_path(bundle.entry_manifest, entry_id)
	var markers: Array = []
	for programme: Dictionary in bundle.scene_programme.entries:
		if programme.entry_id == entry_id: markers = programme.markers
	var compiled := DialogicRuntimeAdapter.compile_runtime_scene_programme(path, entry_id, markers)
	if not compiled.ok: return compiled
	if not compiled.value.label_nodes.has(target.label):
		return _READING_SESSION._content_error("Missing dialogue target: " + target.label,
			{"entry_id": entry_id, "label": target.label})
	var index: int = compiled.value.label_nodes[target.label]
	if index < 0 or index >= compiled.value.nodes.size() or compiled.value.nodes[index].kind != "caption":
		return _READING_SESSION._content_error("Dialogue target has no caption: " + target.label,
			{"entry_id": entry_id, "label": target.label})
	var frame := FrozenPresentationContext.build_scene_frame(entry_id, occurrence)
	if not frame.ok: return frame
	var candidate := _READING_SESSION.new()
	var configured: Dictionary = candidate.configure_scene()
	if not configured.ok: return configured
	var begun: Dictionary = candidate.begin_scene(occurrence)
	if not begun.ok: return begun
	var entered: Dictionary = candidate.admit_scene(entry_id, frame.value, index)
	if not entered.ok: return entered
	var allocation: Dictionary = candidate.ledger.allocate_publication(occurrence, entry_id, occurrence)
	if not allocation.ok: return allocation
	var line_id: String = compiled.value.nodes[index].line_id
	var published: Dictionary = candidate.ledger.publish_line(occurrence, allocation.value, entry_id, line_id, occurrence)
	if not published.ok: return published
	var captured: Dictionary = candidate.capture_view({"line_id": line_id, "publication_id": allocation.value})
	if not captured.ok: return captured
	var frames := FrozenRunContext.derive_current_scene_frames(scene, captured.value)
	if not frames.ok: return frames
	var checkpoint := {"content_version": target.content_version, "entry_id": entry_id,
		"frozen_context": frame.value, "manifest_fingerprint": _ENTRY_MANIFEST.scene_registration_fingerprint(),
		"stage": "scene", "transaction_id": occurrence, "reading_session": captured.value}
	return {"ok": true, "value": checkpoint}

func _prepare_scene_entry(entry_id: String, context: Dictionary) -> Dictionary:
	if _scene_stage_port == null or _scene_stage_fatal or not _scene_stage.is_empty():
		return _command_failure(&"scene_staging_unavailable")
	if not preload("res://scripts/narrative/NarrativeCaptionLedger.gd").valid_scene_frame(context, str(context.get("playback_id", "")), entry_id):
		return _command_failure(&"scene_staging_target_invalid")
	var supplied: Variant = _scene_stage_context.call(entry_id, context)
	if not supplied is Dictionary or not supplied.get("ok", false) or not supplied.get("value") is Dictionary:
		return _command_failure(&"scene_staging_owner_refused")
	var binding: Dictionary = supplied.value
	if not _exact_keys(binding, ["operation_id", "source_checkpoint", "source_occurrence_id",
			"trigger_command_id", "target_id", "target_occurrence_id", "admission_receipt_id", "registration_sha256"]):
		return _command_failure(&"scene_staging_binding_invalid")
	for field: String in ["operation_id", "target_id", "target_occurrence_id", "admission_receipt_id", "registration_sha256"]:
		if not binding[field] is String or binding[field].strip_edges().is_empty(): return _command_failure(&"scene_staging_binding_invalid")
	if not FrozenPresentationContext._primitive(binding) or not (_scene_checkpoint_ref(binding.source_checkpoint) or _scene_publication_ref(binding.source_checkpoint)):
		return _command_failure(&"scene_staging_binding_invalid")
	if has_reading_session():
		if _reading_session.family != "scene" or binding.source_occurrence_id != _reading_session.scene_occurrence \
				or not binding.trigger_command_id is String or binding.trigger_command_id.is_empty():
			return _command_failure(&"scene_staging_source_invalid")
	elif binding.source_occurrence_id != null or binding.trigger_command_id != null or has_active_playback():
		return _command_failure(&"scene_staging_source_invalid")
	var source: Variant = _scene_stage_source.call(binding)
	if not source is Dictionary or not source.get("ok", false): return _command_failure(&"scene_staging_source_invalid")
	var registration := _ENTRY_MANIFEST.scene_contract_tables()
	if not registration.ok or binding.registration_sha256 != registration.value.fingerprint:
		return _command_failure(&"scene_staging_registration_invalid")
	var bundle: Dictionary = registration.bundle
	var target: Dictionary = registration.value.targets.get(binding.target_id, {}).get("target", {})
	if target.is_empty() or target.entry_id != entry_id or context.get("playback_id") != binding.target_occurrence_id \
			or context.get("presentation", {}).get("fields", {}).get("admission_receipt_id") != binding.admission_receipt_id:
		return _command_failure(&"scene_staging_target_invalid")
	var candidate: RefCounted
	var source_session: RefCounted = _reading_session
	var native_source: RefCounted
	var source_entry := _active_entry.duplicate()
	if has_reading_session():
		if _runtime_adapter == null or not _runtime_adapter.has_method("retain_scene_source"):
			return _command_failure(&"scene_staging_source_invalid")
		var retained_source: Dictionary = _runtime_adapter.retain_scene_source(_reading_session)
		if not retained_source.ok: return retained_source
		native_source = retained_source.value
		if not can_capture_reading_checkpoint(): return _command_failure(&"reading_frontier_unavailable")
		if source_session.boundary == "control":
			var held: Dictionary = _runtime_adapter.scene_control_position_view(source_session)
			if not held.ok: return held
		candidate = source_session._fork_scene_live()
		var source_marker := capture_scene_pending_marker()
		if source_marker.ok and source_marker.value.kind in ["thought.pass", "thought.options",
				"challenge.playable", "challenge.end", "challenge.recall"]:
			candidate.mark_next_caption_as_checkpoint()
	else:
		candidate = _READING_SESSION.new()
		var configured: Dictionary = candidate.configure_scene()
		if not configured.ok: return configured
		var begun: Dictionary = candidate.begin_scene(str(binding.operation_id))
		if not begun.ok: return begun
	var path := _ENTRY_MANIFEST.scene_timeline_path(bundle.entry_manifest, entry_id)
	var markers: Array = registration.value.entries.get(entry_id, {}).get("markers", [])
	var compiled := DialogicRuntimeAdapter.compile_runtime_scene_programme(path, entry_id, markers)
	if not compiled.ok: return compiled
	if not compiled.value.label_nodes.has(target.label):
		return _READING_SESSION._content_error("Missing dialogue target: " + target.label,
			{"entry_id": entry_id, "target_id": binding.target_id, "label": target.label})
	var index: int = compiled.value.label_nodes[target.label]
	if index < 0 or index >= compiled.value.nodes.size() or compiled.value.nodes[index].kind != "caption":
		return _READING_SESSION._content_error("Dialogue target has no caption: " + target.label,
			{"entry_id": entry_id, "target_id": binding.target_id, "label": target.label})
	var admitted: Dictionary = candidate.admit_scene(entry_id, context, index)
	if not admitted.ok: return admitted
	var line_id: String = compiled.value.nodes[index].line_id
	var allocation: Dictionary = candidate.ledger.allocate_publication(candidate.command_id, entry_id, candidate.scene_occurrence)
	if not allocation.ok: return allocation
	var published: Dictionary = candidate.ledger.publish_line(candidate.command_id, allocation.value, entry_id, line_id, candidate.scene_occurrence)
	if not published.ok: return published
	var frontier := {"line_id": line_id, "publication_id": allocation.value}
	var reading: Dictionary = candidate.capture_view(frontier)
	if not reading.ok: return reading
	var retained: Dictionary = candidate._retain_scene_live(reading.value)
	if not retained.ok: return retained
	var frame: Dictionary = candidate.ledger.check_session_view(candidate.command_id, entry_id, candidate.scene_occurrence).value
	var checkpoint := {"content_version": target.content_version, "entry_id": entry_id,
		"frozen_context": frame, "manifest_fingerprint": binding.registration_sha256,
		"stage": "scene", "transaction_id": context.transaction_id, "reading_session": retained.reading}
	_scene_stage_serial += 1
	var capability := "scene-stage:%s:%s" % [get_instance_id(), _scene_stage_serial]
	var transport := {"capability_id": capability, "narrative_checkpoint": checkpoint}
	checkpoint.make_read_only()
	transport.make_read_only()
	var retained_binding := binding.duplicate()
	retained_binding.source_checkpoint = binding.source_checkpoint.duplicate()
	retained_binding.source_checkpoint.make_read_only()
	retained_binding.make_read_only()
	_scene_stage = {"candidate": candidate, "candidate_state": retained.value, "transport": transport, "binding": retained_binding,
		"target": target, "binding_sha256": _scene_digest(binding), "checkpoint_sha256": _scene_digest(checkpoint),
		"source_session": source_session, "native_source": native_source,
		"source_entry": source_entry, "runtime": _runtime_adapter, "path": path}
	var accepted: Variant = _scene_stage_port.call("retain_scene_entry", self, capability, retained_binding, checkpoint)
	if not accepted is Dictionary or not accepted.get("ok", false):
		_scene_stage.clear()
		return _command_failure(&"scene_staging_owner_refused")
	return {"ok": true, "value": transport}

func commit_day_entry(candidate: Dictionary) -> Dictionary:
	if _scene_stage_busy: return _command_failure(&"scene_staging_busy")
	_scene_stage_busy = true
	_scene_stage_phase = "commit"
	var result := _commit_scene_entry(candidate)
	_scene_stage_phase = ""
	_scene_stage_busy = false
	return result

func _commit_scene_entry(candidate: Dictionary) -> Dictionary:
	if _scene_stage_fatal or _scene_stage.is_empty() or not _READING_TRAVERSAL._same(candidate, _scene_stage.transport):
		return _command_failure(&"scene_staging_candidate_invalid")
	candidate = _scene_stage.transport
	var ack: Variant = _scene_stage_port.call("consume_scene_entry_ack", candidate.capability_id)
	if not ack is Dictionary or not ack.get("ok", false):
		if not ack is Dictionary or ack.get("committed", true) != false: _scene_stage_fatal = true
		return _command_failure(&"scene_staging_ack_unavailable")
	var value: Variant = ack.get("value")
	if not value is Dictionary or not _exact_keys(value, ["capability_id", "operation_id", "source_checkpoint",
			"target_publication", "binding_sha256", "narrative_checkpoint_sha256"]) \
			or value.capability_id != candidate.capability_id or value.operation_id != _scene_stage.binding.operation_id \
			or not _READING_TRAVERSAL._same(value.source_checkpoint, _scene_stage.binding.source_checkpoint) \
			or value.binding_sha256 != _scene_stage.binding_sha256 \
			or value.narrative_checkpoint_sha256 != _scene_stage.checkpoint_sha256:
		_scene_stage_fatal = true
		return _command_failure(&"scene_staging_ack_invalid")
	var target_ref: Variant = value.target_publication
	if not _scene_publication_ref(target_ref) or target_ref.state_sha256 != _scene_stage.checkpoint_sha256:
		_scene_stage_fatal = true
		return _command_failure(&"scene_staging_ack_invalid")
	_scene_stage_fatal = true
	_scene_stage["live_publication"] = target_ref.duplicate()
	var confirmed_source: Variant = _scene_stage_source.call(_scene_stage.binding)
	if not confirmed_source is Dictionary or not confirmed_source.get("ok", false):
		return _command_failure(&"scene_staging_source_invalid")
	if not _scene_source_current() or not _scene_candidate_current():
		return _command_failure(&"scene_staging_source_invalid")
	if _runtime_adapter == null or not _runtime_adapter.has_method("install_scene_target"):
		return _command_failure(&"scene_staging_native_failed")
	for signal_name: String in ["reading_frontier_restored", "playback_start_failed"]:
		var callback := Callable(self, "_on_" + signal_name)
		if _runtime_adapter.has_signal(signal_name) and not _runtime_adapter.is_connected(signal_name, callback):
			_runtime_adapter.connect(signal_name, callback)
	_scene_stage["installing"] = true
	_scene_stage["install_in_call"] = true
	var installed: Dictionary
	if _scene_stage.native_source != null:
		installed = _runtime_adapter.install_scene_target(_scene_stage.candidate, candidate.narrative_checkpoint, _scene_stage.target, _scene_stage.native_source)
	else:
		installed = _runtime_adapter.install_scene_target(_scene_stage.candidate, candidate.narrative_checkpoint, _scene_stage.target)
	_scene_stage["install_in_call"] = false
	if not installed.ok:
		if not _scene_stage.is_empty():
			READ_ONLY.freeze(installed)
			_scene_stage["native_failure"] = installed
		return installed
	if not _scene_stage.is_empty():
		if _scene_stage.has("native_failure"): return _scene_stage.native_failure
		if installed.get("value", {}).get("pending", false) and not _scene_stage.get("frontier_restored", false):
			return {"ok": true, "value": candidate.narrative_checkpoint, "pending": true}
		var adopted := _adopt_scene_target()
		if not adopted.ok:
			READ_ONLY.freeze(adopted)
			_scene_stage["native_failure"] = adopted
			return adopted
	return {"ok": true, "value": candidate.narrative_checkpoint}

func _scene_source_current() -> bool:
	if _scene_stage.is_empty() or _runtime_adapter != _scene_stage.runtime \
			or _reading_session != _scene_stage.source_session \
			or not _READING_TRAVERSAL._same(_active_entry, _scene_stage.source_entry): return false
	if _scene_stage.source_session == null: return not has_active_playback()
	var checked: Dictionary = _runtime_adapter.validate_scene_source(_scene_stage.native_source, _reading_session)
	return checked.ok

func _scene_candidate_current() -> bool:
	return _scene_stage.candidate._matches_scene_live(_scene_stage.candidate_state)

func _adopt_scene_target() -> Dictionary:
	if _scene_stage.is_empty() or not _scene_stage.get("installing", false) \
			or _scene_stage.has("native_failure") or not _scene_candidate_current():
		return _command_failure(&"scene_staging_native_failed")
	var checkpoint: Dictionary = _scene_stage.transport.narrative_checkpoint
	if _runtime_adapter.has_method("capture_reading_frontier"):
		var frontier: Dictionary = _runtime_adapter.capture_reading_frontier()
		if not frontier.ok or not _READING_TRAVERSAL._same(frontier.value, checkpoint.reading_session.frontier):
			return _command_failure(&"scene_staging_native_failed")
	var target: Dictionary = _scene_stage.target
	_reading_session = _scene_stage.candidate
	_active_entry = {"entry_id": checkpoint.entry_id, "token": _scene_stage.transport.capability_id,
		"stage": "scene", "execution_mode": &"canonical", "transaction_id": checkpoint.transaction_id,
		"content_version": checkpoint.content_version, "frozen_context": checkpoint.frozen_context,
		"context_fingerprint": _scene_digest(checkpoint.frozen_context), "path": _scene_stage.path,
		"label": target.label, "used_fallback": false, "content_locale": "en", "suppress_first_speech": false}
	_scene_stage.clear()
	_scene_stage_fatal = false
	scene_art_changed.emit()
	reading_session_changed.emit()
	if _scene_transition_active: _reveal_scene_transition.call_deferred(_scene_transition_generation)
	return {"ok": true}

static func _scene_checkpoint_ref(value: Variant) -> bool:
	return value is Dictionary and _exact_keys(value, ["checkpoint_id", "checkpoint_sequence", "snapshot_sha256"]) \
		and value.checkpoint_id is String and not value.checkpoint_id.is_empty() \
		and typeof(value.checkpoint_sequence) == TYPE_INT and value.checkpoint_sequence >= 0 \
		and _READING_TRAVERSAL._hash(value.snapshot_sha256)

static func _scene_publication_ref(value: Variant) -> bool:
	return value is Dictionary and _exact_keys(value, ["kind", "state_sha256"]) \
		and value.kind == "live" and _READING_TRAVERSAL._hash(value.state_sha256)

static func _scene_digest(value: Dictionary) -> String:
	var encoded := _CANONICAL_JSON.stringify(value)
	return str(encoded.value).sha256_text() if encoded.ok else ""

const _SCENE_ART := preload("res://scripts/data/ArtManifest.gd")

const _NARRATIVE_PORT_METHODS := ["commit_current_boundary", "preview_checkpoint_id", "capture", "prepare_candidate", "commit", "rollback"]
const _RUNTIME_EVENT_KINDS := ["safe_marker", "effect_transaction", "variable_transaction", "scene_transition", "minesweeper_entry"]
const _PLAYBACK_CONTEXT_KEYS := ["expected_stage", "playback_id", "role", "transaction_id"]

const _ENTRY_MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")
const _CANONICAL_JSON := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const _EXECUTION_MODES: Array[StringName] = [&"canonical", &"rehearsal"]
const _RESUME_CHECKPOINT_KEYS := ["content_version", "entry_id", "frozen_context", "stage", "transaction_id"]
const _READING_CHECKPOINT_KEYS := ["content_version", "entry_id", "frozen_context", "stage", "transaction_id",
	"manifest_fingerprint", "reading_session"]

const _SAFE_MARKERS := [
	"hospital_recovered",
	"contact_history_shown", "invitation_offered", "challenge_ready",
	"dating_pre_done", "dating_post_done",
]

var _current_timeline_id: String = ""
var _current_timeline_context: Dictionary = {}
var _ordinary_playback: Dictionary = {}
var _ordinary_speech_counter := 0
var _speech_publication_generation := 0
var _speech_publication: Dictionary = {}
var _speech_append_base: Dictionary = {}
var _speech_append_requested := false
var _start_in_progress := false
var _pause_handle: Dictionary = {}
var _pause_frontier: Dictionary = {}
var _pause_changing := false
var _retired_pause_handle: Dictionary = {}
var _pause_restore: Dictionary = {}
var _mutation_gate: Object
var _profile: Node
var _preference_adapter: RefCounted
var _cached_preference_plan: Dictionary = {}
var _preferences_bound := false

var _runtime_adapter: RefCounted = null
var _catalog: Script = preload("res://scripts/data/DialogicTimelineCatalog.gd")
var _playback_counter := 0
var _narrative_checkpoint_port: Object = null
var _initialized := false
var _active_transaction: Dictionary = {}

static var _entry_document_cache: Dictionary = {}
var _signal_command_port: Object = null
var _playback_completion_port: Object = null
var _active_entry: Dictionary = {}
const _READING_SESSION := preload("res://scripts/narrative/SoloReadingSession.gd")
var _reading_catalogues: Dictionary = {}
var _hospital_reading_command: Dictionary = {}
var _hospital_reading_token := ""
var _hospital_reading_completed := false
var _reading_session: RefCounted
var _reading_restore_pending: Dictionary = {}
var _reading_restore_adoption := false
var _reading_adoption_checkpoint: Dictionary = {}
var _reading_restore_token := ""
var _reading_resume_frontier: Dictionary = {}
var _scene_restore: Dictionary = {}
const _READING_TRAVERSAL := preload("res://scripts/narrative/ReadingTraversalOperation.gd")
enum ProgressionPhase { IDLE, NEXT_ADMITTING, NEXT_ACKNOWLEDGING, NEXT_ACTIVE, AUTO, SKIP, ACKNOWLEDGING }
var _progression_phase := ProgressionPhase.IDLE
var _signal_receipts: Dictionary = {}


const _STORY_LOCALE := preload("res://scripts/localization/StoryLocalization.gd")

func _ready() -> void:
	var localization := get_node_or_null("/root/LocalizationManager")
	if localization != null:
		localization.locale_changed.connect(_refresh_story_language)
	var profile := get_node_or_null("/root/ProfileManager")
	if profile != null:
		profile.preference_changed.connect(_on_reading_language_preference_changed)

func _on_reading_language_preference_changed(path: StringName, _value: Variant) -> void:
	if path in [&"preferences.language.secondary_locale_id", &"preferences.language.dual_enabled"]:
		_self_talk_cache_key.clear()
		reading_languages_changed.emit()

func _secondary_reading_locale() -> String:
	var profile := get_node_or_null("/root/ProfileManager") if is_inside_tree() else null
	if profile == null or not profile.get_preference(&"preferences.language.dual_enabled", false): return ""
	return str(profile.get_preference(&"preferences.language.secondary_locale_id", ""))

func capture_current_bilingual_presentation() -> Dictionary:
	var line := _story_line()
	var secondary := _secondary_reading_locale()
	if line.is_empty():
		return {"ok": true, "value": {"text": "", "content_locale": _current_locale(),
			"secondary_text": "", "secondary_locale": "", "dual_enabled": not secondary.is_empty()}}
	var pair := _STORY_LOCALE.pair(_current_locale(), secondary, line.line_id, line.text)
	pair["dual_enabled"] = not secondary.is_empty()
	return {"ok": true, "value": pair}

func _story_line() -> Dictionary:
	var runtime := get_node_or_null("/root/Dialogic")
	if runtime == null: return {}
	var index: int = runtime.current_event_idx
	if index < 0 or index >= runtime.current_timeline_events.size(): return {}
	var event: Variant = runtime.current_timeline_events[index]
	if not event is DialogicTextEvent: return {}
	var parts: PackedStringArray = event.get_property_translation_key("text").split("/")
	if parts.size() != 3 or parts[0] != "Text" or parts[2] != "text": return {}
	return {"line_id": parts[1], "text": event.get_property_translated("text")}

func _translate_story_text(source: String) -> String:
	var line := _story_line()
	if line.get("text") != source: return source
	if _STORY_LOCALE.catalog("en").get(line.line_id) != source: return source
	return _STORY_LOCALE.display_markup(_STORY_LOCALE.text(_current_locale(), line.line_id, source))

func _refresh_story_language(_locale: String) -> void:
	_speech_publication.clear()
	var line := _story_line()
	if line.is_empty() or not _STORY_LOCALE.catalog("en").has(line.line_id):
		reading_languages_changed.emit()
		return
	var runtime := get_node_or_null("/root/Dialogic")
	var translated: String = runtime.Text.parse_text(line.text, 0)
	runtime.current_state_info["text"] = translated
	for node: Node in get_tree().get_nodes_in_group("dialogic_dialog_text"):
		if not node.enabled: continue
		var ratio: float = node.visible_ratio
		node.text = translated
		node.visible_ratio = ratio
		runtime.current_state_info["text_parsed"] = node.get_parsed_text()
	reading_languages_changed.emit()


func configure_mutation_gate(gate: Object) -> Dictionary:
	if gate == null or not gate.has_signal("capability_changed"):
		return _command_failure(&"invalid_mutation_gate")
	for method in [&"acquire", &"release", &"guard_external", &"is_active", &"get_active_owner", &"is_internal_owner_active", &"latch_fatal", &"is_fatal_latched"]:
		if not gate.has_method(method):
			return _command_failure(&"invalid_mutation_gate")
	if _mutation_gate != null and _mutation_gate.get_instance_id() != gate.get_instance_id():
		return _command_failure(&"mutation_gate_already_configured")
	var already := _mutation_gate != null
	_mutation_gate = gate
	return {"ok": true, "code": &"ok", "value": {"gate_instance_id": gate.get_instance_id(), "already_configured": already}, "receipt": {}}


func bind_profile_preferences(profile: Node, preference_adapter: RefCounted = null) -> Dictionary:
	if _preferences_bound:
		return _command_failure(&"already_initialized")
	if profile == null or not profile.has_method("get_preference_group"):
		return _command_failure(&"invalid_profile_manager")
	var dialogic := get_node_or_null("/root/Dialogic")
	if dialogic == null:
		return _command_failure(&"dialogic_missing")
	_preference_adapter = preference_adapter
	if _preference_adapter == null:
		_preference_adapter = preload("res://scripts/narrative/DialogicPreferenceAdapter.gd").new()
	var bound: Dictionary = _preference_adapter.call(&"bind", dialogic)
	if not bound.get("ok", false):
		return bound
	var prepared: Dictionary = _preference_adapter.call(&"prepare", {"reading": profile.get_preference_group(&"reading")})
	if not prepared.get("ok", false):
		return prepared
	var previous_skip_profile: Object = _skip_profile
	var previous_skip_mode := _skip_mode
	var skip_context := configure_skip_context(profile, prepared["value"]["skip_mode"])
	if not skip_context.get("ok", false):
		return skip_context
	var applied: Dictionary = _preference_adapter.call(&"apply_silent", prepared["value"])
	if not applied.get("ok", false):
		_skip_profile = previous_skip_profile
		_skip_mode = previous_skip_mode
		return applied
	_profile = profile
	_cached_preference_plan = prepared["value"]
	_preferences_bound = true
	if profile.has_signal("preference_changed") and not profile.preference_changed.is_connected(_on_profile_preference_changed):
		profile.preference_changed.connect(_on_profile_preference_changed)
	if dialogic.has_signal("timeline_started") and not dialogic.timeline_started.is_connected(_on_dialogic_timeline_started):
		dialogic.timeline_started.connect(_on_dialogic_timeline_started)
	return {"ok": true, "code": &"ok", "value": _cached_preference_plan.duplicate(), "receipt": {}}


func apply_profile_preferences(changed_path: StringName = &"") -> Dictionary:
	if not _preferences_bound or _profile == null:
		return _command_failure(&"not_initialized")
	if changed_path != &"" and changed_path not in [
		&"preferences.reading.reveal_speed",
		&"preferences.reading.auto_delay",
		&"preferences.reading.auto_enabled",
		&"preferences.reading.skip_mode",
	]:
		return {"ok": true, "code": &"ok", "value": _cached_preference_plan.duplicate(), "receipt": {}, "unchanged": true}
	var prepared: Dictionary = _preference_adapter.call(&"prepare", {"reading": _profile.get_preference_group(&"reading")})
	if not prepared.get("ok", false):
		return prepared
	var applied: Dictionary = _preference_adapter.call(&"apply_silent", prepared["value"])
	if not applied.get("ok", false):
		return applied
	_cached_preference_plan = prepared["value"]
	set_skip_mode(_cached_preference_plan["skip_mode"])
	return {"ok": true, "code": &"ok", "value": _cached_preference_plan.duplicate(), "receipt": {}}


func reapply_cached_preferences_after_clear() -> Dictionary:
	if not _preferences_bound or _cached_preference_plan.is_empty():
		return _command_failure(&"not_initialized")
	return _preference_adapter.call(&"apply_silent", _cached_preference_plan)


func _on_profile_preference_changed(path: StringName, _value: Variant) -> void:
	var applied := apply_profile_preferences(path)
	if not applied.get("ok", false):
		_latch_preference_fatal(&"committed_preference_apply", applied)


func _on_dialogic_timeline_started(_timeline: Variant = null) -> void:
	var applied := reapply_cached_preferences_after_clear()
	if not applied.get("ok", false):
		_latch_preference_fatal(&"timeline_started_reapply", applied)
		return
	preference_boundary_step.emit(&"profile_preferences_reapplied")


func is_dialogic_available() -> bool:
	var plugin_present := FileAccess.file_exists("res://addons/dialogic/plugin.cfg")
	var runtime := get_node_or_null("/root/Dialogic")
	return plugin_present and runtime != null


@warning_ignore("unused_parameter")

func get_current_scene_art() -> Dictionary:
	var entry_id := ""
	var context: Dictionary = {}
	if not _active_entry.is_empty():
		entry_id = str(_active_entry.get("entry_id", ""))
		context = _active_entry.get("frozen_context", {})
	elif not _ordinary_playback.is_empty():
		context = _ordinary_playback.get("context", {})
		entry_id = str(context.get("entry_id", _ordinary_playback.get("timeline_id", "")))
	var show_portraits := not entry_id.is_empty()
	var source := {"entry_id": entry_id, "show_portraits": show_portraits}
	if _active_entry.get("stage") == "scene":
		var game := get_node_or_null("/root/GameState") if is_inside_tree() else null
		if game != null:
			var presentation: Dictionary = game.get_scene_presentation()
			if not presentation.is_empty(): source["presentation"] = presentation
	return source


func _capture_presentation_frontier() -> Dictionary:
	return _runtime_adapter.capture_pause_frontier()

func _set_presentation_paused(value: bool) -> Dictionary:
	return _runtime_adapter.set_paused(value)


func _prepare_scene_art() -> void:
	scene_art_changed.emit()
	var source := get_current_scene_art()
	var art: Dictionary = source.presentation if source.has("presentation") else _SCENE_ART.get_scene_art(source.entry_id)
	var dating := str(source.entry_id).begins_with("dating.")
	if not dating and (str(source.entry_id).is_empty() or (str(art.get("background", "")).is_empty() \
		and art.get("portraits", []).is_empty() and str(art.get("cg", "")).is_empty())): return
	_prepare_witnessed_style()


func _prepare_witnessed_style() -> Dictionary:
	var runtime := get_node_or_null("/root/Dialogic") if is_inside_tree() else null
	if runtime == null or _runtime_adapter == null \
			or not _runtime_adapter.has_method("is_bound_to_runtime") \
			or not _runtime_adapter.is_bound_to_runtime(runtime): return {"ok": true, "value": {"isolated": true}}
	var adapter := _runtime_adapter
	if not runtime.has_method("get_subsystem"):
		return _command_failure(&"scene_caption_style_unavailable")
	var styles: Object = runtime.get_subsystem("Styles")
	if not is_instance_valid(styles) or not styles.has_method("load_style") or not styles.has_method("get_layout_node"):
		return _command_failure(&"scene_caption_style_unavailable")
	const STYLE := preload("res://dialogic/styles/witnessed_caption_style.tres")
	styles.load_style(STYLE.resource_path, get_tree().root, true, false)
	if not is_instance_valid(runtime) or not is_instance_valid(styles) or _runtime_adapter != adapter \
			or get_node_or_null("/root/Dialogic") != runtime or not adapter.is_bound_to_runtime(runtime):
		return _command_failure(&"scene_caption_style_changed")
	var layout: Variant = styles.get_layout_node()
	if not layout is Node or not is_instance_valid(layout) or layout.is_queued_for_deletion() \
			or layout.get_meta("style", null) != STYLE:
		return _command_failure(&"scene_caption_style_unavailable")
	var ancestor: Node = layout.get_parent()
	while ancestor != null:
		if ancestor.is_queued_for_deletion(): return _command_failure(&"scene_caption_style_changed")
		ancestor = ancestor.get_parent()
	return {"ok": true}


func _ensure_runtime_adapter(dialogic: Node) -> Dictionary:
	if _runtime_adapter != null:
		return {"ok": true}
	var adapter := preload("res://scripts/narrative/DialogicRuntimeAdapter.gd").new()
	var bound := adapter.bind_runtime(dialogic)
	if not bound.get("ok", false):
		return bound
	_connect_runtime_adapter(adapter)
	return {"ok": true}


var _scene_control_audio_encounter := ""

func _on_scene_presentation_commands_requested(commands: Array) -> void:
	var game := get_node_or_null("/root/GameState")
	if game == null: return
	var applied: Dictionary = game.apply_scene_presentation_commands(commands)
	if not applied.ok:
		_runtime_adapter.halt_with_error(applied)
		return
	scene_art_changed.emit()

func _on_scene_audio_cues_requested(cues: Array, suppress_sfx: bool) -> void:
	var game := get_node_or_null("/root/GameState")
	if game == null: return
	var applied: Dictionary = game.apply_scene_audio_cues(cues, suppress_sfx or _skip_audio_pending)
	if not applied.ok: _runtime_adapter.halt_with_error(applied)

func apply_scene_arrival_audio(cues: Array) -> Dictionary:
	if cues.is_empty(): return {"ok": true}
	var runtime := get_node_or_null("/root/Dialogic")
	return get_node("/root/GameState").apply_scene_audio_cues(cues,
		(runtime != null and runtime.Inputs.auto_skip.enabled))

func apply_scene_control_audio(marker_id: String) -> Dictionary:
	if not has_reading_session() or _reading_session.family != "scene": return {"ok": true}
	var index: int = _reading_session.scene_index + (1 if _reading_session.boundary == "line" else 0)
	var nodes: Array = _reading_session._scene_nodes[_reading_session.latest_entry]
	if _reading_session.boundary == "control" and nodes[index].get("marker_id") == marker_id:
		return {"ok": true}
	while index < nodes.size() and nodes[index].kind == "control":
		if nodes[index].marker_id == marker_id: break
		index += 1
	if index >= nodes.size() or nodes[index].get("marker_id") != marker_id: return {"ok": true}
	var cues: Array = nodes[index].get("audio_cues", [])
	var commands: Array = nodes[index].get("presentation_commands", [])
	if cues.is_empty() and commands.is_empty(): return {"ok": true}
	var frontier: Dictionary = _runtime_adapter.capture_reading_frontier()
	if not frontier.ok: return frontier
	var encounter: String = _reading_session.scene_occurrence + ":" + str(frontier.value.publication_id) + ":" + marker_id
	if encounter == _scene_control_audio_encounter: return {"ok": true}
	var game := get_node_or_null("/root/GameState")
	var runtime := get_node_or_null("/root/Dialogic")
	var applied: Dictionary = game.apply_scene_presentation_commands(commands)
	if not applied.ok: return applied
	if not commands.is_empty(): scene_art_changed.emit()
	applied = game.apply_scene_audio_cues(cues, (runtime != null and runtime.Inputs.auto_skip.enabled))
	if applied.ok: _scene_control_audio_encounter = encounter
	return applied

func _connect_runtime_adapter(adapter: RefCounted) -> void:
	_runtime_adapter = adapter
	_connect_speech_runtime()
	if adapter.has_signal("scene_presentation_commands_requested") and not adapter.is_connected("scene_presentation_commands_requested", _on_scene_presentation_commands_requested):
		adapter.connect("scene_presentation_commands_requested", _on_scene_presentation_commands_requested)
	if adapter.has_signal("scene_audio_cues_requested") and not adapter.is_connected("scene_audio_cues_requested", _on_scene_audio_cues_requested):
		adapter.connect("scene_audio_cues_requested", _on_scene_audio_cues_requested)
	if adapter.has_signal("reading_frontier_restored") and not adapter.is_connected("reading_frontier_restored", _on_reading_frontier_restored):
		adapter.connect("reading_frontier_restored", _on_reading_frontier_restored)
	if adapter.has_signal("caption_publication_recorded") and not adapter.is_connected("caption_publication_recorded", _on_reading_publication):
		adapter.connect("caption_publication_recorded", _on_reading_publication)
	if adapter.has_signal("timeline_ended_signal") and not adapter.timeline_ended_signal.is_connected(_on_runtime_timeline_ended):
		adapter.timeline_ended_signal.connect(_on_runtime_timeline_ended)
	if adapter.has_signal("runtime_signal_event") and not adapter.runtime_signal_event.is_connected(_on_runtime_signal_event):
		adapter.runtime_signal_event.connect(_on_runtime_signal_event)
	if adapter.has_signal("playback_start_failed") and not adapter.playback_start_failed.is_connected(_on_playback_start_failed):
		adapter.playback_start_failed.connect(_on_playback_start_failed)


func _connect_speech_runtime() -> void:
	var dialogic := get_node_or_null("/root/Dialogic")
	if dialogic == null or not dialogic.has_method("has_subsystem") \
			or not dialogic.has_method("get_subsystem") or not dialogic.has_subsystem("Text"):
		return
	var text: Object = dialogic.get_subsystem("Text")
	if text == null:
		return
	var modifier := {"method": _translate_story_text, "type": 0, "order": 10}
	if not text.text_modifiers.has(modifier):
		text.text_modifiers.append(modifier)
		text.load_parse_stack()
	if text.has_signal("about_to_show_text") and not text.about_to_show_text.is_connected(_on_speech_about_to_show_text):
		text.about_to_show_text.connect(_on_speech_about_to_show_text)
	if text.has_signal("text_started") and not text.text_started.is_connected(_on_speech_text_started):
		text.text_started.connect(_on_speech_text_started)


func _on_speech_about_to_show_text(info: Dictionary) -> void:
	var append_value: Variant = info.get("append", false)
	_speech_append_requested = append_value is bool and bool(append_value)
	_speech_append_base = _speech_publication if _speech_append_requested else {}
	_speech_publication_generation += 1
	_speech_publication = {}


func _on_speech_text_started(_info: Dictionary) -> void:
	var owner := _current_speech_owner()
	var native := _current_native_speech_frontier()
	if owner.is_empty() or native.is_empty():
		_speech_append_base.clear()
		_speech_append_requested = false
		_speech_publication.clear()
		return
	var content_locale := str(owner.get("content_locale", ""))
	var dialogic := get_node_or_null("/root/Dialogic")
	var state: Variant = dialogic.get("current_state_info") if dialogic != null else null
	var display_text := str((state as Dictionary).get("text_parsed", "")) if state is Dictionary else ""
	if content_locale.is_empty() or display_text.strip_edges().is_empty():
		_speech_append_base.clear()
		_speech_append_requested = false
		_speech_publication.clear()
		return
	var identity := {
		"bridge_id": get_instance_id(),
		"owner_kind": owner.kind,
		"owner_token": owner.token,
		"timeline_id": owner.timeline_id,
		"runtime_generation": native.runtime_generation,
		"event_index": native.event_index,
		"segment_index": native.segment_index,
		"publication_generation": _speech_publication_generation,
	}
	if _speech_publication.get("identity", {}) == identity:
		return
	var suppress_replay := bool(owner.get("suppress_first_speech", false))
	if suppress_replay:
		_consume_first_speech_suppression(owner)
	var primary_text := display_text
	if _speech_append_requested:
		var prior_identity: Dictionary = _speech_append_base.get("identity", {})
		var prior_display := str(_speech_append_base.get("display_text", ""))
		var same_source: bool = not prior_identity.is_empty() \
			and prior_identity.get("owner_kind") == identity.owner_kind \
			and str(prior_identity.get("owner_token", "")) == str(identity.owner_token) \
			and str(prior_identity.get("timeline_id", "")) == str(identity.timeline_id) \
			and int(prior_identity.get("runtime_generation", -1)) == int(identity.runtime_generation) \
			and int(prior_identity.get("event_index", -1)) == int(identity.event_index) \
			and int(prior_identity.get("segment_index", -1)) + 1 == int(identity.segment_index) \
			and str(_speech_append_base.get("content_locale", "")) == content_locale
		if not same_source or prior_display.is_empty() or not display_text.begins_with(prior_display) \
				or display_text.length() == prior_display.length():
			if not suppress_replay:
				_speech_append_base.clear()
				_speech_append_requested = false
				_speech_publication.clear()
				return
		else:
			primary_text = display_text.substr(prior_display.length())
	_speech_append_base.clear()
	_speech_append_requested = false
	_speech_publication = {
		"identity": identity,
		"primary_text": primary_text,
		"display_text": display_text,
		"content_locale": content_locale,
		"suppress_replay": suppress_replay,
	}


func _current_native_speech_frontier() -> Dictionary:
	var dialogic := get_node_or_null("/root/Dialogic")
	if dialogic == null or not dialogic.has_method("get_timeline_generation"):
		return {}
	var state: Variant = dialogic.get("current_state_info")
	if not state is Dictionary:
		return {}
	var event_index: Variant = dialogic.get("current_event_idx")
	if typeof(event_index) != TYPE_INT or int(event_index) < 0:
		return {}
	var segment: Variant = (state as Dictionary).get("text_sub_idx", 0)
	if typeof(segment) != TYPE_INT or int(segment) < 0:
		return {}
	return {"runtime_generation": int(dialogic.call("get_timeline_generation")),
		"event_index": int(event_index), "segment_index": int(segment)}


func _current_speech_owner() -> Dictionary:
	if _scene_stage_fatal: return {}
	var owner: Dictionary = {}
	if not _active_entry.is_empty():
		owner = {"kind": &"entry", "token": str(_active_entry.get("token", "")),
			"timeline_id": str(_active_entry.get("entry_id", "")),
			"content_locale": str(_active_entry.get("content_locale", "")),
			"suppress_first_speech": bool(_active_entry.get("suppress_first_speech", false))}
	elif not _ordinary_playback.is_empty():
		owner = {"kind": &"ordinary", "token": str(_ordinary_playback.get("speech_token", "")),
			"timeline_id": str(_ordinary_playback.get("timeline_id", "")),
			"content_locale": str(_ordinary_playback.get("content_locale", "")),
			"suppress_first_speech": bool(_ordinary_playback.get("suppress_first_speech", false))}
	if str(owner.get("token", "")).is_empty() or str(owner.get("timeline_id", "")).is_empty() \
			or str(owner.get("content_locale", "")).is_empty():
		return {}
	var line := _story_line()
	if not line.is_empty() and _STORY_LOCALE.has_translation(_current_locale(), line.line_id, line.text):
		owner["content_locale"] = _current_locale()
	return owner


func _consume_first_speech_suppression(owner: Dictionary) -> void:
	match owner.kind:
		&"entry":
			if str(_active_entry.get("token", "")) == str(owner.token):
				_active_entry["suppress_first_speech"] = false
		&"ordinary":
			if str(_ordinary_playback.get("speech_token", "")) == str(owner.token):
				_ordinary_playback["suppress_first_speech"] = false


func capture_current_speech_presentation() -> Dictionary:
	if _speech_publication.is_empty():
		return _command_failure(&"speech_presentation_unavailable")
	var owner := _current_speech_owner()
	var native := _current_native_speech_frontier()
	var identity: Dictionary = _speech_publication.get("identity", {})
	if owner.is_empty() or native.is_empty() \
			or int(identity.get("bridge_id", 0)) != get_instance_id() \
			or identity.get("owner_kind") != owner.get("kind") \
			or str(identity.get("owner_token", "")) != str(owner.get("token", "")) \
			or str(identity.get("timeline_id", "")) != str(owner.get("timeline_id", "")) \
			or int(identity.get("runtime_generation", -1)) != int(native.runtime_generation) \
			or int(identity.get("event_index", -1)) != int(native.event_index) \
			or int(identity.get("segment_index", -1)) != int(native.segment_index) \
			or int(identity.get("publication_generation", -1)) != _speech_publication_generation \
			or str(_speech_publication.get("content_locale", "")) != str(owner.get("content_locale", "")):
		return _command_failure(&"speech_presentation_changed")
	var publication := _speech_publication.duplicate()
	publication.identity = identity.duplicate()
	var thoughts := capture_self_talk_presentation()
	if thoughts.ok and not str(thoughts.value.current_thought).is_empty():
		publication.primary_text += "\n" + str(thoughts.value.current_thought)
	return {"ok": true, "code": &"ok", "value": publication, "receipt": {}}


func _on_playback_start_failed(failure: Dictionary, halt_runtime: bool = false) -> void:
	if not _scene_restore.is_empty() and _scene_restore.get("native_started", false) and not _scene_restore.get("confirmed", false):
		_fail_scene_activation(failure)
		return
	if _scene_stage.has("live_publication"):
		_scene_stage_fatal = true
		READ_ONLY.freeze(failure)
		_scene_stage["native_failure"] = failure
		_clear_scene_transition()
		return
	if _runtime_adapter != null and _runtime_adapter.has_method("release_frozen_presentation"):
		_runtime_adapter.release_frozen_presentation()
	var ordinary := _ordinary_playback
	var ordinary_id := str(ordinary.get("timeline_id", ""))
	var entry := _active_entry
	var before: Dictionary = ordinary.get("cache_before", {})
	_ordinary_playback = {}
	_active_entry = {}
	scene_art_changed.emit()
	if not before.is_empty():
		_current_timeline_id = str(before.id)
		_current_timeline_context = before.context
	if ordinary.has("runtime_before"):
		_restore_playback_started = false
		_pending_resume_token = ""
	READ_ONLY.freeze(failure)
	if halt_runtime and _runtime_adapter != null:
		_runtime_adapter.halt_with_error(failure)
	if ordinary.has("runtime_before") and failure.get("code") != &"runtime_playback_replaced":
		_runtime_adapter.restore_captured_state(ordinary.runtime_before)
	if not ordinary_id.is_empty():
		ordinary_playback_failed.emit(ordinary_id, failure)
	if not entry.is_empty():
		if not _hospital_reading_command.is_empty() and entry.get("token") == _hospital_reading_token:
			retire_reading_session()
			ordinary_playback_failed.emit("hospital.faint", failure)
		entry_playback_failed.emit(str(entry.token), str(entry.entry_id), failure)
	timeline_failed.emit(failure)


func get_current_timeline_id() -> String:
	return _current_timeline_id


func get_current_narrative_checkpoint() -> Dictionary:
	if has_reading_session():
		var captured := capture_reading_checkpoint()
		return captured.value if captured.ok else {"entry_id": "", "reading_capture_failure": str(captured.get("code", "unavailable"))}
	if _current_timeline_id.is_empty():
		return {}
	return _current_timeline_context


func timeline_marker(marker_id: String, payload: Dictionary = {}) -> void:
	if not (marker_id in _SAFE_MARKERS):
		push_warning("DialogicBridge: ignoring unknown timeline marker '%s'." % marker_id)
		return
	emit_signal("timeline_marker_received", marker_id, payload)


func _current_locale() -> String:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_method("get_locale"):
		return loc.get_locale()
	return "en"


func _command_failure(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "details": {}, "receipt": {}}


func _latch_preference_fatal(phase: StringName, result: Dictionary) -> void:
	var failure := {
		"source": "DialogicBridge",
		"phase": String(phase),
		"code": String(result.get("code", &"dialogic_preference_failure")),
		"details": result,
	}
	if _mutation_gate != null:
		_mutation_gate.call(&"latch_fatal", failure)
	timeline_failed.emit({"ok": false, "code": &"dialogic_preference_failure", "details": failure, "receipt": {}})


var _pending_resume_token := ""
var _resume_counter := 0
var _restore_playback_started := false


func capture_restore_state() -> Dictionary:
	var backup := {"timeline_id": _current_timeline_id, "timeline_context": _current_timeline_context,
		"reading_owner": _reading_session, "reading_pending": _reading_restore_pending,
		"scene_restore": _scene_restore.duplicate(), "reading_adoption": _reading_restore_adoption,
		"reading_adoption_checkpoint": _reading_adoption_checkpoint, "reading_restore_token": _reading_restore_token,
		"hospital_command": _hospital_reading_command, "hospital_token": _hospital_reading_token,
		"hospital_completed": _hospital_reading_completed}
	READ_ONLY.freeze(backup)
	return {"ok": true, "code": &"ok", "value": {"backup": backup}}


func rollback_restore_silent(backup: Dictionary) -> Dictionary:
	var reading_backup: Variant = backup.get("backup", backup)
	if not _scene_restore.is_empty() and _scene_restore.get("started", false) \
			and (not reading_backup is Dictionary or not reading_backup.get("scene_restore") is Dictionary \
			or reading_backup.scene_restore.get("operation_id") != _scene_restore.operation_id):
		return _command_failure(&"scene_activation_forward_only")
	if reading_backup is Dictionary:
		READ_ONLY.freeze(reading_backup)
		_scene_restore = reading_backup.get("scene_restore", {}).duplicate()
		if not _reading_restore_token.is_empty() and _active_entry.get("token") == _reading_restore_token:
			abort_current_entry(&"reading_restore_rolled_back")
		_reading_session = reading_backup.get("reading_owner")
		_reading_restore_pending = reading_backup.get("reading_pending", {})
		_reading_restore_adoption = bool(reading_backup.get("reading_adoption", false))
		_reading_adoption_checkpoint = reading_backup.get("reading_adoption_checkpoint", {})
		_reading_restore_token = str(reading_backup.get("reading_restore_token", ""))
		_hospital_reading_command = reading_backup.get("hospital_command", {})
		_hospital_reading_token = str(reading_backup.get("hospital_token", ""))
		_hospital_reading_completed = bool(reading_backup.get("hospital_completed", false))
	if is_pause_restore_pending():
		if _pause_restore.get("cancelled", false): return _pause_failure(&"pause_restore_committed")
		_pause_restore["plan"] = {}
		_pause_restore["staged"] = false
		_pause_restore["finalized"] = false
		return _pause_success({"restored": true})
	var source: Variant = reading_backup
	if typeof(source) != TYPE_DICTIONARY or not (source as Dictionary).has("timeline_id"):
		return {"ok": false, "code": &"invalid_narrative_backup", "message": "narrative backup requires a timeline_id"}
	var runtime_before: Dictionary = _ordinary_playback.get("runtime_before", source)
	if _restore_playback_started:
		_restore_playback_started = false
		_ordinary_playback = {}
		_runtime_adapter.halt_with_error({"ok": false, "code": &"restore_rolled_back"})
	_current_timeline_id = str((source as Dictionary)["timeline_id"])
	var ctx: Variant = (source as Dictionary).get("timeline_context", {})
	_current_timeline_context = ctx if ctx is Dictionary else {}
	_pending_resume_token = ""
	if _runtime_adapter != null and _runtime_adapter.has_method("restore_captured_state"):
		_runtime_adapter.restore_captured_state(runtime_before)
	return {"ok": true, "code": &"ok"}


func initialize(catalog: Script = null, runtime_adapter: RefCounted = null) -> Dictionary:
	_catalog = catalog if catalog != null else preload("res://scripts/data/DialogicTimelineCatalog.gd")
	if runtime_adapter != null:
		if _runtime_adapter != null and _runtime_adapter != runtime_adapter:
			return _command_failure(&"runtime_adapter_already_bound")
		_connect_runtime_adapter(runtime_adapter)
	_initialized = true
	return {"ok": true, "code": &"ok", "value": {}, "receipt": {}}


func configure_narrative_checkpoint_port(port: Object) -> Dictionary:
	if port == null:
		return _command_failure(&"invalid_narrative_checkpoint_port")
	for method in _NARRATIVE_PORT_METHODS:
		if not port.has_method(method):
			return _command_failure(&"invalid_narrative_checkpoint_port")
	if _narrative_checkpoint_port != null and _narrative_checkpoint_port.get_instance_id() != port.get_instance_id():
		return _command_failure(&"narrative_checkpoint_port_already_configured")
	var already := _narrative_checkpoint_port != null
	_narrative_checkpoint_port = port
	return {"ok": true, "code": &"ok", "value": {"port_instance_id": port.get_instance_id(), "already_configured": already}, "receipt": {}}


signal reached_replay_finished(result: Dictionary)
var _replay_profile: Object
var _reached_replay: Dictionary = {}
const _REPLAY_CARD := preload("res://scripts/ui/Day7PreludeSurface.gd")
var _replay_counter := 0
func configure_reached_replay(profile: Object) -> Dictionary:
	if profile == null or not profile.has_method("get_gallery_discovery_snapshot"):
		return _command_failure(&"invalid_replay_profile")
	if _replay_profile != null and _replay_profile != profile:
		return _command_failure(&"replay_profile_already_configured")
	_replay_profile = profile
	return {"ok": true}

func get_scene_passage(passage_id: String) -> Dictionary:
	var registered: Dictionary = preload("res://scripts/narrative/DialogicEntryManifest.gd").scene_contract_tables()
	if not registered.ok: return registered
	var passages: Dictionary = registered.value.passages
	if not passages.has(passage_id): return _command_failure(&"scene_passage_unavailable")
	return {"ok": true, "value": passages[passage_id]}

func replay_scene_passage(passage_id: String) -> Dictionary:
	if not _initialized or _replay_profile == null or not is_inside_tree(): return _command_failure(&"replay_unconfigured")
	if has_active_playback() or not _reached_replay.is_empty(): return _command_failure(&"narrative_playback_active")
	if _mutation_gate != null:
		var guarded: Dictionary = _mutation_gate.guard_external(&"gallery_replay")
		if not guarded.ok: return guarded
	var discovery: Dictionary = _replay_profile.get_gallery_discovery_snapshot()
	if not discovery.get("ok", false): return discovery
	if passage_id not in discovery.value.ending_ids: return _command_failure(&"ending_not_discovered")
	var passage := get_scene_passage(passage_id)
	if not passage.ok: return passage
	var reading := _READING_SESSION.new()
	var prepared: Dictionary = reading.configure_scene()
	if not prepared.ok: return prepared
	_replay_counter += 1
	_reached_replay = {"signature_id": passage_id, "token": "passage-replay-%d" % _replay_counter,
		"passage": passage.value, "passage_index": 0, "passage_reading": reading}
	var card := _scene_passage_replay_card()
	var surface := _REPLAY_CARD.new()
	var configured: Dictionary = surface.configure(card, _acknowledge_passage_card, _current_locale())
	if not configured.ok:
		surface.free()
		return _reached_start_failure(configured, passage_id)
	if _replay_profile.has_method("get_preference") and not surface.bind_typography_preferences(_replay_profile):
		surface.free()
		return _reached_start_failure(_command_failure(&"replay_typography_unavailable"), passage_id)
	_reached_replay["surface"] = surface
	_reached_replay["card"] = card
	surface.use_presentation_receipts()
	surface.advance_requested.connect(_on_scene_passage_advance_requested)
	add_child(surface)
	return {"ok": true, "code": &"started", "receipt": {"entry_id": passage.value.entry_id,
		"playback_token": _reached_replay.token}}

func _scene_passage_replay_card() -> Dictionary:
	var line: Dictionary = _reached_replay.passage.captions[_reached_replay.passage_index]
	var locale := _current_locale()
	var titles := {"en": "Ending", "zh-CN": "结局", "zh-HK": "結局", "ja": "エンディング", "ko": "엔딩"}
	var body: String = _STORY_LOCALE.text(locale, line.line_id, line.text)
	if line.has("self_talk"):
		body += "\n\n" + _STORY_LOCALE.text(locale, line.self_talk.line_id, line.self_talk.text)
	return {"receipt": {"entry_id": _reached_replay.passage.entry_id,
		"view_token": str(_reached_replay.token) + ":" + str(_reached_replay.passage_index), "line_id": line.line_id},
		"title": titles.get(locale, "Ending"), "body": body}

func _on_scene_passage_advance_requested(receipt: Dictionary) -> void:
	if _reached_replay.is_empty() or not _reached_replay.has("passage") or receipt != _reached_replay.card.receipt: return
	_reached_replay.passage_index += 1
	if _reached_replay.passage_index == _reached_replay.passage.captions.size():
		_finish_reached_replay("completed")
		return
	var card := _scene_passage_replay_card()
	_reached_replay.card = card
	var shown: Dictionary = _reached_replay.surface.present_card(card)
	if not shown.ok: _finish_reached_replay("failed", str(shown.get("code", "replay_failed")))

func _reached_start_failure(failure: Dictionary, signature_id: String) -> Dictionary:
	if str(_reached_replay.get("signature_id", "")) != signature_id:
		return failure
	var result := failure.duplicate()
	result["failure_phase"] = &"start"
	result["signature_id"] = signature_id
	_finish_reached_replay("failed", str(failure.get("code", "replay_failed")), &"start")
	return result

func _acknowledge_passage_card(receipt: Dictionary) -> Dictionary:
	if _reached_replay.is_empty() or not _reached_replay.has("surface") \
			or receipt != _reached_replay.card.receipt:
		return _command_failure(&"replay_identity_mismatch")
	var surface: Node = _reached_replay.surface
	if not is_instance_valid(surface) or not surface.has_drawn_card(_reached_replay.card):
		return _command_failure(&"replay_presentation_not_drawn")
	var reading: RefCounted = _reached_replay.passage_reading
	var beat: Dictionary = reading._caption_variants_by_line[receipt.line_id]
	return _replay_profile.mark_caption_variant_witnessed(beat, reading.registry)

func cancel_reached_replay(signature_id: String) -> Dictionary:
	if _reached_replay.is_empty(): return {"ok": true}
	if str(_reached_replay.signature_id) != signature_id: return _command_failure(&"replay_identity_mismatch")
	return _finish_reached_replay("cancelled")

func _finish_reached_replay(outcome: String, code: String = "", failure_phase: StringName = &"") -> Dictionary:
	if _reached_replay.is_empty(): return {"ok": true}
	var result := {"ok": true, "signature_id": _reached_replay.signature_id,
		"playback_token": _reached_replay.token, "outcome": outcome, "code": code}
	if failure_phase != &"": result["failure_phase"] = failure_phase
	var surface: Node = _reached_replay.get("surface")
	_reached_replay = {}
	if is_instance_valid(surface):
		surface.hide()
		surface.queue_free()
	result.make_read_only()
	reached_replay_finished.emit(result)
	return result

const _SKIP_POLICY := preload("res://scripts/narrative/SkipPolicy.gd")

var _skip_profile: Object = null
var _skip_mode: StringName = _SKIP_POLICY.READ_ONLY
var _skip_audio_pending := false
static var _skip_line_owners: Dictionary = {}
static var _line_witness_stages: Array = []
var _line_presentation: Dictionary = {}
var _line_ack_fatal_failure: Dictionary = {}


func configure_skip_context(profile: Object, mode: StringName) -> Dictionary:
	if profile == null or not profile.has_method("is_line_visited") or not profile.has_method("mark_line_visited"):
		return _command_failure(&"invalid_visited_history_provider")
	if _skip_line_owners.is_empty():
		var entries := _ensure_entry_document()
		if not entries.get("ok", false): return entries
		var ids := _ENTRY_MANIFEST.load_ids_default()
		if not ids.get("ok", false): return ids
		var owners := {}
		var scene_registry: bool = ids.value.get("kind") == "scene_ids_registry"
		var registered_lines: Array = ids.value.lines if scene_registry else ids.value.reply_lines
		for line: Dictionary in registered_lines:
			owners[line.line_id] = line.owning_entry_id
		for entry: Dictionary in entries.value.entries:
			for atom: Dictionary in entry.get("observer_atoms", []):
				owners[atom.line_id] = entry.entry_id
		for signal_record: Dictionary in ids.value.signals:
			if not scene_registry and signal_record.signal_id == "history.line.witness":
				_line_witness_stages = signal_record.allowed_source_stages
		_skip_line_owners = owners
	if _skip_profile != profile:
		_line_presentation.clear()
		_line_ack_fatal_failure = {}
	_skip_profile = profile
	_skip_mode = mode
	return {"ok": true, "code": &"ok",
		"value": {"mode": _SKIP_POLICY.evaluate(mode, true, &"text")["mode"]}, "receipt": {}}


func set_skip_mode(mode: StringName) -> Dictionary:
	_skip_mode = mode
	return {"ok": true, "code": &"ok", "value": {"mode": mode}, "receipt": {}}


func can_skip_current_line() -> bool:
	if has_reading_session() and _reading_session.family == "hospital": return false
	return _progression_phase not in [ProgressionPhase.NEXT_ADMITTING, ProgressionPhase.NEXT_ACKNOWLEDGING, ProgressionPhase.NEXT_ACTIVE] \
		and _line_presentation_context({}, false).get("ok", false)


func can_next_current_line() -> bool:
	return _progression_phase == ProgressionPhase.IDLE and _can_prepare_next()


func _can_prepare_next() -> bool:
	if not has_reading_session() or _reading_session.family != "scene": return false
	if _reading_session.boundary == "control": return project_scene_optional_frontier().get("ok", false)
	return capture_scene_pending_marker().get("ok", false) and _line_presentation_context().get("ok", false)


func request_next(expected_frontier: Dictionary) -> Dictionary:
	READ_ONLY.freeze(expected_frontier)
	var result: Dictionary = await _perform_next(expected_frontier)
	if result.get("code") == &"reading_content_error" and is_inside_tree():
		var bootstrap := get_node_or_null("/root/ApplicationBootstrap")
		if bootstrap != null: bootstrap.show_content_error(result)
	if result.get("code") != &"coalesced":
		READ_ONLY.freeze(result)
		next_request_finished.emit(expected_frontier, result)
	return result


func _perform_next(expected_frontier: Dictionary) -> Dictionary:
	if _progression_phase in [ProgressionPhase.NEXT_ADMITTING, ProgressionPhase.NEXT_ACKNOWLEDGING, ProgressionPhase.NEXT_ACTIVE]:
		return {"ok": true, "code": &"coalesced"} if expected_frontier == _admitting_frontier else _command_failure(&"reading_next_command_conflict")
	if _progression_phase != ProgressionPhase.IDLE:
		return _command_failure(&"reading_next_unavailable")
	_progression_phase = ProgressionPhase.NEXT_ADMITTING
	_admitting_frontier = expected_frontier
	var result: Dictionary
	if has_reading_session() and _reading_session.family == "scene" and _reading_session.boundary == "control":
		var current := capture_scene_optional_frontier()
		result = _scene_event_context_provider.get_object().continue_optional_scene_challenge() if current.get("ok", false) and current == expected_frontier else _command_failure(&"presentation_frontier_changed")
		if not result.get("ok", false) and capture_scene_optional_frontier(false) == expected_frontier:
			result = result.merged({"scene_departure_profile_revision": _skip_profile.get_profile_revision()}, true)
	else:
		result = await _perform_caption_next(expected_frontier)
	_progression_phase = ProgressionPhase.IDLE
	_admitting_frontier = {}
	return result


func _prepare_caption_departure(expected_frontier: Dictionary) -> Dictionary:
	if expected_frontier.is_empty() or not _can_prepare_next():
		return _command_failure(&"reading_next_unavailable")
	var current := _line_presentation_context(expected_frontier)
	if not current.ok: return current
	if _skip_profile.get_preference(&"preferences.reading.auto_enabled", false):
		return _command_failure(&"reading_next_auto_enabled")
	_retain_line_presentation(current.value)
	if not _runtime_adapter.is_current_line_complete() and not _line_presentation.was_visited:
		var completed: Dictionary = _runtime_adapter.reveal_current_line(true)
		if not completed.get("ok", false): return completed
		if not _line_presentation_context(expected_frontier).get("ok", false):
			return _command_failure(&"presentation_frontier_changed")
	var acknowledged := _acknowledge_next_source(expected_frontier)
	if not acknowledged.get("ok", false): return acknowledged
	return current


func _perform_caption_next(expected_frontier: Dictionary) -> Dictionary:
	var current := _prepare_caption_departure(expected_frontier)
	if not current.ok: return current
	var finished := request_scene_marker_step(expected_frontier)
	if not finished.get("ok", false) and _line_presentation_context(expected_frontier).get("ok", false):
		finished = finished.merged({"scene_departure_profile_revision": _skip_profile.get_profile_revision()}, true)
	return finished


func is_rehearsal_playback() -> bool:
	return not _reached_replay.is_empty() or _active_entry.get("execution_mode", &"canonical") == &"rehearsal"


func requires_line_presentation_acknowledgement() -> bool:
	return not _active_entry.is_empty() and not is_rehearsal_playback() \
		and _line_witness_stage_allowed() \
		and _runtime_adapter != null and (_has_exact_caption_source() \
			or _skip_line_owners.has(str(_runtime_adapter.current_line_id())))


func is_current_line_presentation_acknowledged() -> bool:
	var current := _line_presentation_context()
	return current.get("ok", false) and _line_presentation.get("identity") == current.value \
		and _line_presentation.get("acknowledged", false) \
		and (_line_presentation.get("restored", false) or _is_presentation_witnessed(current.value))


func capture_current_line_presentation_frontier() -> Dictionary:
	var current: Dictionary
	if has_reading_session() and _reading_session.family == "scene" and _reading_session.boundary == "control":
		current = project_scene_optional_frontier(false)
	else:
		current = _line_presentation_context({}, false)
	if current.ok: READ_ONLY.freeze(current)
	return current


func can_auto_advance_current_line() -> bool:
	return _progression_phase == ProgressionPhase.IDLE and _auto_line_context().get("ok", false)


func request_auto_step(expected_frontier: Dictionary) -> Dictionary:
	if expected_frontier.is_empty(): return _command_failure(&"presentation_frontier_changed")
	if _progression_phase != ProgressionPhase.IDLE:
		return _command_failure(&"reading_command_in_progress")
	_progression_phase = ProgressionPhase.AUTO
	var admitted := _auto_line_context(expected_frontier)
	if not admitted.get("ok", false):
		_progression_phase = ProgressionPhase.IDLE
		return admitted
	var result: Dictionary
	var marker := capture_scene_pending_marker()
	if marker.get("ok", false):
		result = _scene_event_context_provider.get_object().advance_scene_registered_marker(_scene_playable.get("event", {}))
	else:
		result = _runtime_adapter.advance_one_event()
	_progression_phase = ProgressionPhase.IDLE
	return result


func _auto_line_context(expected_frontier: Dictionary = {}) -> Dictionary:
	var current := _line_presentation_context(expected_frontier)
	if not current.get("ok", false): return current
	if not _skip_profile.has_method("get_preference") \
			or not _skip_profile.get_preference(&"preferences.reading.auto_enabled", false):
		return _command_failure(&"auto_off")
	if _line_presentation.get("identity") != current.value \
			or not _line_presentation.get("acknowledged", false) \
			or not (_line_presentation.get("restored", false) or _is_presentation_witnessed(current.value)):
		return _command_failure(&"auto_line_unacknowledged")
	if not _runtime_adapter.has_method("is_current_line_complete") \
			or not _runtime_adapter.is_current_line_complete():
		return _command_failure(&"auto_line_revealing")
	if _runtime_adapter.classify_next_event() != &"text" and not capture_scene_pending_marker().get("ok", false):
		return _command_failure(&"auto_boundary")
	return _line_presentation_context(current)


func acknowledge_current_line_presentation(expected_frontier: Dictionary) -> Dictionary:
	if _progression_phase in [ProgressionPhase.ACKNOWLEDGING, ProgressionPhase.NEXT_ACKNOWLEDGING]:
		return _command_failure(&"presentation_acknowledgement_in_progress")
	if _progression_phase not in [ProgressionPhase.IDLE, ProgressionPhase.AUTO, ProgressionPhase.SKIP]:
		return _command_failure(&"reading_command_in_progress")
	var parent_phase := _progression_phase
	_progression_phase = ProgressionPhase.ACKNOWLEDGING
	var result := _record_line_presentation(expected_frontier)
	_progression_phase = parent_phase
	return result


func _record_line_presentation(expected_frontier: Dictionary) -> Dictionary:
	if expected_frontier.is_empty(): return _command_failure(&"presentation_frontier_changed")
	var current := _line_presentation_context(expected_frontier)
	if not current.get("ok", false): return current
	var identity: Dictionary = current.value
	_retain_line_presentation(identity)
	if _line_presentation.get("restored", false): _line_presentation.acknowledged = true
	if not _line_presentation.acknowledged:
		var marked: Dictionary
		if identity.has("caption_variant") and _reading_session.family == "scene":
			var beats: Array[Dictionary] = _reading_session.scene_pair_beats(identity.line_id)
			var game := get_node_or_null("/root/GameState") if is_inside_tree() else null
			var checkpoint_id: String = game.get_scene_presentation_checkpoint_id() if game != null else ""
			marked = _skip_profile.stage_caption_history(beats, checkpoint_id)
		else:
			marked = _skip_profile.mark_caption_variant_witnessed(identity.caption_variant, _reading_session.registry) \
				if identity.has("caption_variant") else _skip_profile.mark_line_visited(str(identity.line_id))
		if (marked.get("fatal", false) or marked.get("code") == &"indeterminate_commit") \
				and is_instance_valid(_skip_profile) and _skip_profile.get_instance_id() == identity.profile_id:
			READ_ONLY.freeze(marked)
			_line_ack_fatal_failure = marked
			if is_inside_tree():
				var bootstrap := get_node_or_null("/root/ApplicationBootstrap")
				if bootstrap != null:
					bootstrap.show_content_error.call_deferred(_line_ack_fatal_failure)
		if not _line_ack_fatal_failure.is_empty(): return _line_ack_fatal_failure
		var after := _line_presentation_context(expected_frontier)
		if not after.get("ok", false) or after.value != identity:
			return _command_failure(&"presentation_frontier_changed")
		if not marked.get("ok", false):
			return marked
		if not _is_presentation_witnessed(identity):
			return _command_failure(&"presentation_frontier_changed")
		_line_presentation.acknowledged = true
	return {"ok": true, "code": &"acknowledged", "value": {}, "receipt": {
		"line_id": identity.line_id, "entry_id": identity.entry_id,
		"playback_token": identity.token,
		"was_visited_before_presentation": _line_presentation.was_visited}}


func _has_exact_caption_source() -> bool:
	return has_reading_session() and _reading_session.catalogue.has(_active_entry.get("entry_id", ""))


func _line_witness_stage_allowed() -> bool:
	var stage := str(_active_entry.get("stage", ""))
	if _has_exact_caption_source() and _reading_session.family == "scene":
		return stage == "scene" and can_capture_reading_checkpoint()
	return stage == str(_active_entry.get("entry_id", "")).get_slice(".", 4) \
		if _has_exact_caption_source() else stage in _line_witness_stages


func _is_presentation_witnessed(identity: Dictionary) -> bool:
	if identity.has("caption_variant") and has_reading_session() and _reading_session.family == "scene":
		for beat: Dictionary in _reading_session.scene_pair_beats(identity.line_id):
			if not _skip_profile.is_caption_variant_witnessed(beat): return false
		return true
	return _skip_profile.is_caption_variant_witnessed(identity.caption_variant) \
		if identity.has("caption_variant") else _skip_profile.is_line_visited(str(identity.line_id))


func _retain_line_presentation(identity: Dictionary) -> void:
	var visited := _is_presentation_witnessed(identity)
	if _line_presentation.get("identity") != identity \
			or (_line_presentation.get("acknowledged", false) and not visited and not _line_presentation.get("restored", false)):
		_line_presentation = {"identity": identity,
			"was_visited": visited, "acknowledged": false, "unseen_stop_delivered": false,
			"restored": identity.has("caption_publication") and _scene_restore.get("restored_caption", {}) == {
				"token": identity.token, "caption_publication": identity.caption_publication}}


func _line_presentation_context(expected_frontier: Dictionary = {}, guard_mutation: bool = true) -> Dictionary:
	if guard_mutation and _scene_transition_active: return _command_failure(&"scene_transition_active")
	if guard_mutation and is_computer_caption_held(): return _command_failure(&"computer_caption_held")
	if is_rehearsal_playback(): return _command_failure(&"rehearsal_commit_denied")
	if _active_entry.is_empty(): return _command_failure(&"no_active_entry")
	if guard_mutation and not _line_ack_fatal_failure.is_empty(): return _line_ack_fatal_failure
	if not _pause_handle.is_empty() or _pause_changing or (is_inside_tree() and get_tree().paused):
		return _command_failure(&"narrative_suspended")
	if guard_mutation and (not _active_transaction.is_empty() or is_pause_restore_pending()):
		return _command_failure(&"presentation_transaction_active")
	if guard_mutation and _mutation_gate != null:
		var guarded: Dictionary = _mutation_gate.guard_external(&"line_presentation")
		if not guarded.get("ok", false): return guarded
	if not is_instance_valid(_skip_profile) or _runtime_adapter == null:
		return _command_failure(&"skip_context_not_configured")
	var token := str(_active_entry.get("token", ""))
	if token.is_empty(): return _command_failure(&"stale_playback_token")
	var stage := str(_active_entry.get("stage", ""))
	if not _line_witness_stage_allowed(): return _command_failure(&"SIGNAL_STAGE_NOT_ALLOWED")
	var line_id: String = str(_runtime_adapter.current_line_id())
	if line_id.is_empty(): return _command_failure(&"no_current_line")
	var caption_variant := {}
	var caption_publication := {}
	if _has_exact_caption_source():
		if not _skip_profile.has_method("is_caption_variant_witnessed") \
				or not _skip_profile.has_method("mark_caption_variant_witnessed"):
			return _command_failure(&"invalid_caption_witness_provider")
		if not _runtime_adapter.has_method("capture_reading_frontier"):
			return _command_failure(&"reading_frontier_unavailable")
		var publication: Dictionary = _runtime_adapter.capture_reading_frontier()
		if not publication.get("ok", false): return publication
		if publication.value.get("line_id") != line_id:
			return _command_failure(&"presentation_frontier_changed")
		var registered: Dictionary = _reading_session.current_caption_variant_view(_active_entry.entry_id, publication.value)
		if not registered.get("ok", false): return registered
		caption_variant = registered.value
		caption_publication = publication.value
	else:
		if not _skip_line_owners.has(line_id): return _command_failure(&"unregistered_line_id")
		if _skip_line_owners[line_id] != _active_entry.get("entry_id"):
			return _command_failure(&"line_not_owned_by_current_entry")
	var frontier: Dictionary = _runtime_adapter.capture_pause_frontier()
	if not frontier.get("ok", false): return frontier
	if frontier.value.get("paused", false): return _command_failure(&"narrative_suspended")
	var captured := {"ok": true, "value": {"token": token, "stage": stage,
		"entry_id": _active_entry.entry_id, "line_id": line_id, "frontier": frontier,
		"profile_id": _skip_profile.get_instance_id()}}
	if not caption_variant.is_empty():
		captured.value["caption_variant"] = caption_variant
		captured.value["caption_publication"] = caption_publication
		captured.value["caption_session_id"] = _reading_session.command_id
	if not expected_frontier.is_empty() and captured != expected_frontier:
		return _command_failure(&"presentation_frontier_changed")
	return captured


func request_skip_step() -> Dictionary:
	if _progression_phase in [ProgressionPhase.ACKNOWLEDGING, ProgressionPhase.NEXT_ACKNOWLEDGING]:
		return _command_failure(&"presentation_acknowledgement_in_progress")
	if _progression_phase == ProgressionPhase.SKIP:
		return _command_failure(&"skip_step_in_progress")
	if _progression_phase != ProgressionPhase.IDLE:
		return _command_failure(&"reading_command_in_progress")
	_progression_phase = ProgressionPhase.SKIP
	var result := _perform_skip_step()
	_progression_phase = ProgressionPhase.IDLE
	return result


func _perform_skip_step() -> Dictionary:
	if has_reading_session() and _reading_session.family == "hospital":
		return _command_failure(&"reading_skip_unavailable")
	if is_rehearsal_playback(): return _command_failure(&"rehearsal_commit_denied")
	if not _pause_handle.is_empty():
		return _command_failure(&"narrative_suspended")
	if _skip_profile == null or _runtime_adapter == null:
		return _command_failure(&"skip_context_not_configured")
	var line_id: String = str(_runtime_adapter.current_line_id())
	if line_id.is_empty():
		return _command_failure(&"no_current_line")
	if _active_entry.is_empty(): return _command_failure(&"line_not_owned_by_current_entry")
	var entry_token: String = str(_active_entry.get("token", ""))
	var frontier: Dictionary = _runtime_adapter.capture_pause_frontier()
	if not frontier.get("ok", false): return frontier
	var presentation := _line_presentation_context()
	if not presentation.get("ok", false): return presentation
	_retain_line_presentation(presentation.value)
	var revealed: Dictionary = _runtime_adapter.reveal_current_line(true)
	if not revealed.get("ok", false):
		return revealed
	if not _skip_frontier_matches(frontier, entry_token):
		return _command_failure(&"skip_frontier_changed")
	var marked := acknowledge_current_line_presentation(presentation)
	if not marked.get("ok", false):
		if marked.get("code") == &"presentation_frontier_changed":
			return _command_failure(&"skip_frontier_changed")
		return marked
	if not _skip_frontier_matches(frontier, entry_token):
		return _command_failure(&"skip_frontier_changed")
	var next_boundary: StringName = _runtime_adapter.classify_next_event()
	var was_visited_before_reveal: bool = _line_presentation.was_visited or _line_presentation.unseen_stop_delivered
	var decision: Dictionary = _SKIP_POLICY.evaluate(_skip_mode, was_visited_before_reveal, next_boundary)
	if decision.mode == _SKIP_POLICY.READ_ONLY and not was_visited_before_reveal \
			and next_boundary != &"validation_error":
		_line_presentation.unseen_stop_delivered = true
	if bool(decision["advance"]):
		_skip_audio_pending = true
		var advanced: Dictionary = _runtime_adapter.advance_one_event()
		if not advanced.get("ok", false):
			_skip_audio_pending = false
			return advanced
	return {"ok": true, "code": &"ok", "value": decision, "receipt": {
		"line_id": line_id,
		"was_visited_before_reveal": was_visited_before_reveal,
		"next_boundary": next_boundary,
	}}


func _skip_frontier_matches(frontier: Dictionary, entry_token: String) -> bool:
	return _pause_handle.is_empty() and not _active_entry.is_empty() \
		and str(_active_entry.get("token", "")) == entry_token \
		and _runtime_adapter.capture_pause_frontier() == frontier


func provide_transaction_narrative_checkpoint(transaction_id: String, source_id: String, checkpoint_kind: StringName) -> Dictionary:
	if transaction_id.is_empty() or source_id.is_empty():
		return _command_failure(&"invalid_transaction_identity")
	if String(checkpoint_kind) not in ["effect_transaction", "variable_transaction"]:
		return _command_failure(&"invalid_checkpoint_kind")
	if _active_transaction.is_empty():
		return _command_failure(&"no_active_transaction")
	if str(_active_transaction["transaction_id"]) != transaction_id \
			or str(_active_transaction["source_id"]) != source_id \
			or String(_active_transaction["kind"]) != String(checkpoint_kind):
		return _command_failure(&"transaction_identity_mismatch")
	return {"ok": true, "code": &"ok",
		"value": {"narrative_checkpoint": {"timeline_id": _active_transaction.timeline_id,
			"boundary": {"kind": _active_transaction.kind, "transaction_id": transaction_id}}},
		"receipt": {}}


func _handle_narrative_transaction(kind: String, payload: Dictionary) -> void:
	if _mutation_gate != null:
		var guarded: Variant = _mutation_gate.call(&"guard_external", &"dialogic_narrative_transaction")
		if typeof(guarded) == TYPE_DICTIONARY and not (guarded as Dictionary).get("ok", true):
			narrative_validation_failed.emit(guarded)
			return
	var transaction_id := str(payload.get("transaction_id", ""))
	var source_id := str(payload.get("source_id", ""))
	if transaction_id.is_empty() or source_id.is_empty():
		narrative_validation_failed.emit({"ok": false, "code": &"invalid_transaction_identity", "details": payload})
		return
	var game_state := get_node_or_null("/root/GameState")
	if game_state == null:
		narrative_validation_failed.emit({"ok": false, "code": &"game_state_unavailable", "details": {}})
		return
	_active_transaction = {
		"kind": kind, "transaction_id": transaction_id, "source_id": source_id,
		"timeline_id": _current_timeline_id,
	}
	var committed: Dictionary = {}
	if kind == "effect_transaction":
		var raw_ids: Variant = payload.get("effect_ids", [])
		if typeof(raw_ids) != TYPE_ARRAY:
			_active_transaction = {}
			narrative_validation_failed.emit({"ok": false, "code": &"invalid_effect_ids", "details": payload})
			return
		var effect_ids: Array[String] = []
		for raw: Variant in (raw_ids as Array):
			if typeof(raw) != TYPE_STRING:
				_active_transaction = {}
				narrative_validation_failed.emit({"ok": false, "code": &"invalid_effect_ids", "details": payload})
				return
			effect_ids.append(str(raw))
		committed = game_state.commit_effect_transaction(transaction_id, effect_ids, source_id)
	else:
		committed = game_state.commit_variable_transaction(transaction_id, str(payload.get("variable_id", "")), payload.get("value"), source_id)
	_active_transaction = {}
	if not committed.get("ok", false):
		narrative_validation_failed.emit(committed)


func restore_captured_state(backup: Dictionary) -> Dictionary:
	return rollback_restore_silent(backup)


static func _ensure_entry_document() -> Dictionary:
	if not _entry_document_cache.is_empty():
		return {"ok": true, "value": _entry_document_cache}
	var selected := _ENTRY_MANIFEST.scene_contract_tables()
	if selected.ok: return {"ok": true, "value": selected.bundle.entry_manifest}
	if selected.code != &"scene_registration_absent": return selected
	var loaded: Dictionary = _ENTRY_MANIFEST.load_default()
	if not loaded.get("ok", false):
		return loaded
	var validated: Dictionary = _ENTRY_MANIFEST.validate_document(loaded["value"])
	if not validated.get("ok", false):
		return validated
	_entry_document_cache = loaded["value"]
	return {"ok": true, "value": _entry_document_cache}


static func _entry_record(entry_id: String) -> Dictionary:
	var document := _ensure_entry_document()
	if not document.get("ok", false):
		return {}
	for record: Variant in ((document["value"] as Dictionary).get("entries", []) as Array):
		if record is Dictionary and str((record as Dictionary).get("entry_id", "")) == entry_id:
			return record
	return {}


static func _exact_keys(target: Dictionary, keys: Array) -> bool:
	return target.size() == keys.size() and target.has_all(keys)


func configure_signal_command_port(port: Object) -> Dictionary:
	if port == null or not port.has_method("commit_signal"):
		return _command_failure(&"invalid_signal_command_port")
	if _signal_command_port != null and _signal_command_port.get_instance_id() != port.get_instance_id():
		return _command_failure(&"signal_command_port_already_configured")
	var already := _signal_command_port != null
	_signal_command_port = port
	return {"ok": true, "code": &"ok", "value": {"port_instance_id": port.get_instance_id(), "already_configured": already}, "receipt": {}}


func configure_playback_completion_port(port: Object) -> Dictionary:
	if port == null or not port.has_method("complete_entry"):
		return _command_failure(&"invalid_playback_completion_port")
	if _playback_completion_port != null and _playback_completion_port.get_instance_id() != port.get_instance_id():
		return _command_failure(&"playback_completion_port_already_configured")
	var already := _playback_completion_port != null
	_playback_completion_port = port
	return {"ok": true, "code": &"ok", "value": {"port_instance_id": port.get_instance_id(), "already_configured": already}, "receipt": {}}


func _reading_catalogue_for_entry(entry_id: String) -> _READING_SESSION:
	return _reading_catalogues.get("hospital" if entry_id.begins_with("hospital.faint.day") else "solo")


func _reading_command_entry(command: Dictionary) -> String:
	if command.get("timeline_id") == "hospital.faint":
		return str(command.get("context", {}).get("presentation", {}).get("fields", {}).get("entry_id", ""))
	return str(command.get("timeline_id", ""))


func _reading_command_matches(command: Dictionary, checkpoint: Dictionary) -> bool:
	var saved: Dictionary = checkpoint.get("reading_session", {}).get("ledger", {})
	var context: Dictionary = saved.get("frozen_context", {})
	if context.get("entry_id", context.get("pre_entry_id")) != _reading_command_entry(command) \
			or context.get("completion_transaction_id") != command.get("completion_transaction_id"):
		return false
	for frame: Dictionary in saved.get("entry_contexts", {}).values():
		if frame.get("playback_id") != str(command.get("physical_token", "")) + ":" + str(frame.get("expected_stage", "")):
			return false
	return true


func retire_reading_session() -> void:
	_hospital_reading_command = {}
	_hospital_reading_token = ""
	_hospital_reading_completed = false
	_reading_session = null
	_clear_scene_transition()
	_reading_restore_adoption = false
	_reading_adoption_checkpoint = {}
	reading_session_changed.emit()


func has_reading_session() -> bool:
	return _reading_session != null and _reading_session.ledger != null


func can_capture_reading_checkpoint() -> bool:
	if has_reading_session() and _reading_session.family == "scene":
		if _scene_stage_fatal or _progression_phase == ProgressionPhase.NEXT_ACTIVE or _pause_changing or not _reading_restore_pending.is_empty() \
				or _reading_session.latest_entry.is_empty() or _reading_session.boundary not in ["line", "control"] \
				or _active_entry.get("entry_id") != _reading_session.latest_entry \
				or _runtime_adapter == null or not _runtime_adapter.has_method("can_capture_reading_frontier"):
			return false
		if _reading_session.boundary == "control":
			var control_frame: Dictionary = _reading_session.ledger.check_session_view(_reading_session.command_id,
				_reading_session.latest_entry, _reading_session.scene_occurrence)
			return control_frame.ok and _READING_TRAVERSAL._same(control_frame.value, _active_entry.get("frozen_context")) \
				and _runtime_adapter.has_method("scene_control_position_view") \
				and _runtime_adapter.has_method("project_scene_control_frontier") \
				and _runtime_adapter.project_scene_control_frontier(_reading_session, false).get("ok", false)
		var frame: Dictionary = _reading_session.ledger.check_session_view(_reading_session.command_id,
			_reading_session.latest_entry, _reading_session.scene_occurrence)
		if not frame.ok or not _READING_TRAVERSAL._same(frame.value, _active_entry.get("frozen_context")):
			return false
		return _runtime_adapter.can_capture_reading_frontier()
	if _progression_phase == ProgressionPhase.NEXT_ACTIVE or not has_reading_session() or _reading_session.latest_entry.is_empty() \
			or not _reading_restore_pending.is_empty(): return false
	if _reading_session.boundary == "between_entries": return not has_active_playback()
	return not _active_entry.is_empty() and _active_entry.get("entry_id") == _reading_session.latest_entry \
		and _runtime_adapter != null and _runtime_adapter.has_method("can_capture_reading_frontier") \
		and _runtime_adapter.can_capture_reading_frontier()


func capture_reading_checkpoint(complete_reveal: bool = false) -> Dictionary:
	var checkpoint := _reading_checkpoint_view(complete_reveal)
	if not checkpoint.ok: return checkpoint
	checkpoint.value.reading_session = _READING_SESSION.retain_scene_reading(checkpoint.value.reading_session)
	READ_ONLY.freeze(checkpoint.value)
	return checkpoint

func matches_reading_checkpoint(expected: Dictionary) -> bool:
	var current := _reading_checkpoint_view()
	return current.ok and current.value == expected

func _reading_checkpoint_view(complete_reveal: bool = false) -> Dictionary:
	if complete_reveal and not _pause_handle.is_empty(): return _command_failure(&"narrative_suspended")
	if not can_capture_reading_checkpoint(): return _command_failure(&"reading_frontier_unavailable")
	var frontier := {}
	if _reading_session.boundary == "line":
		var native_frontier: Dictionary = _runtime_adapter.complete_reading_frontier() if complete_reveal \
			else _runtime_adapter.capture_reading_frontier()
		if not native_frontier.ok: return native_frontier
		frontier = native_frontier.value
	var session_snapshot: Dictionary = _runtime_adapter.scene_control_position_view(_reading_session) \
		if _reading_session.family == "scene" and _reading_session.boundary == "control" else _reading_session.capture_view(frontier)
	if not session_snapshot.ok: return session_snapshot
	var entry_id: String = _reading_session.latest_entry
	var context: Dictionary
	var manifest_fingerprint: String
	if _reading_session.family == "scene":
		var frame := preload("res://scripts/narrative/NarrativeCaptionLedger.gd")._scene_frame_view(
			session_snapshot.value.ledger.entry_contexts, session_snapshot.value.occurrence_id, entry_id)
		if not frame.ok: return frame
		context = frame.value
		manifest_fingerprint = session_snapshot.value.registration_sha256
	else:
		var document := _ensure_entry_document()
		if not document.ok: return document
		context = session_snapshot.value.ledger.entry_contexts[entry_id]
		manifest_fingerprint = _ENTRY_MANIFEST.fingerprint(document.value)
	return {"ok": true, "value": {"content_version": int(_reading_session.catalogue[entry_id].content_version),
		"entry_id": entry_id, "frozen_context": context, "manifest_fingerprint": manifest_fingerprint,
		"stage": str(context.expected_stage), "transaction_id": str(context.transaction_id),
		"reading_session": session_snapshot.value}}


func complete_paused_reading_reveal(handle: Dictionary, text_node: DialogicNode_DialogText) -> Dictionary:
	if _pause_changing or handle.is_empty() or handle != _pause_handle:
		return _pause_failure(&"invalid_suspension_handle")
	var suspended := get_state()
	if not suspended.get("ok", false): return suspended
	var before := capture_reading_checkpoint(false)
	if not before.get("ok", false): return before
	if _runtime_adapter == null or not _runtime_adapter.has_method("complete_paused_reading_frontier"):
		return _command_failure(&"reading_frontier_unavailable")
	_pause_changing = true
	var completed: Dictionary = _runtime_adapter.complete_paused_reading_frontier(text_node)
	_pause_changing = false
	if not completed.get("ok", false): return completed
	if not matches_reading_checkpoint(before.value) or not get_state().get("ok", false):
		return _pause_failure(&"pause_source_changed")
	return completed


func get_scene_caption_memory(expected_presentation: Dictionary) -> Dictionary:
	if expected_presentation.is_empty() or not has_reading_session() \
			or _reading_session.family != "scene" or _reading_session.boundary != "line":
		return _command_failure(&"reading_frontier_unavailable")
	var current := _line_presentation_context(expected_presentation)
	if not current.ok: return current
	var projected: Dictionary = _scene_day_history(current.value.caption_publication)
	if not projected.ok: return projected
	projected.value.captions = projected.value.captions.filter(func(row: Dictionary) -> bool: return not row.get("self_talk", false))
	projected.value["presentation"] = current
	return _STORY_LOCALE.localize_caption_rows(projected, _current_locale(), _secondary_reading_locale())


var _self_talk_cache_key: Array = []
var _self_talk_cache: Dictionary = {}

func capture_self_talk_presentation() -> Dictionary:
	if not has_reading_session() or _reading_session.family != "scene":
		_self_talk_cache_key.clear()
		_self_talk_cache.clear()
		return {"ok": true, "value": {"rows": [], "live_start": 0, "current_thought": "", "current_thought_id": ""}}
	var captured: Dictionary = _runtime_adapter.capture_reading_frontier()
	if not captured.ok: return captured
	var key: Array = [_reading_session.get_instance_id(), captured.value, _current_locale(), _secondary_reading_locale()]
	if key == _self_talk_cache_key: return _self_talk_cache
	var projected: Dictionary = _reading_session.project_self_talk(captured.value)
	if not projected.ok: return projected
	for row: Dictionary in projected.value.rows:
		row.merge(_STORY_LOCALE.pair(_current_locale(), _secondary_reading_locale(), row.id, row.text), true)
	projected.value.current_thought = _STORY_LOCALE.text(_current_locale(),
		projected.value.current_thought_id, projected.value.current_thought)
	_self_talk_cache_key = key
	_self_talk_cache = projected
	return projected


func get_reading_history_source() -> Dictionary:
	if not can_capture_reading_checkpoint(): return _command_failure(&"reading_frontier_unavailable")
	var frontier := {}
	if _reading_session.family == "scene" and _reading_session.boundary == "control":
		var held: Dictionary = _runtime_adapter.scene_control_position_view(_reading_session)
		if not held.ok: return held
	if _reading_session.boundary == "line":
		var captured: Dictionary = _runtime_adapter.capture_reading_frontier()
		if not captured.ok: return captured
		frontier = captured.value
	return {"ok": true, "value": {"session_id": _reading_session.command_id, "frontier": frontier}}


func get_reading_history() -> Dictionary:
	var source := get_reading_history_source()
	if not source.ok: return source
	var frontier: Dictionary = source.value.frontier
	var history: Dictionary = _scene_day_history(frontier) if _reading_session.family == "scene" else _reading_session.project(frontier)
	return _STORY_LOCALE.localize_caption_rows(history, _current_locale(), _secondary_reading_locale())


func _scene_day_history(frontier: Dictionary) -> Dictionary:
	return _reading_session.project_scene_day_history(frontier)


func prepare_scene_reading_candidate(expanded: Dictionary, entry_contexts: Dictionary = {}) -> Dictionary:
	var checkpoint: Dictionary = expanded.value
	if not _exact_keys(checkpoint, _READING_CHECKPOINT_KEYS) or not checkpoint.get("reading_session") is Dictionary \
			or typeof(checkpoint.get("content_version")) != TYPE_INT or checkpoint.content_version <= 0 \
			or not checkpoint.get("entry_id") is String or typeof(checkpoint.get("stage")) != TYPE_STRING \
			or checkpoint.stage != "scene":
		return _command_failure(&"reading_checkpoint_invalid")
	for key: String in ["entry_id", "manifest_fingerprint", "stage", "transaction_id"]:
		if typeof(checkpoint.get(key)) != TYPE_STRING or checkpoint[key].strip_edges().is_empty():
			return _command_failure(&"reading_checkpoint_invalid")
	var selected := _ENTRY_MANIFEST.scene_contract_tables()
	if not selected.ok or checkpoint.manifest_fingerprint != selected.value.fingerprint:
		return _command_failure(&"reading_catalogue_mismatch")
	var candidate: _READING_SESSION = expanded.get("session")
	if candidate == null:
		candidate = _READING_SESSION.new()
		var configured: Dictionary = candidate.configure_scene()
		if not configured.ok: return configured
		var restored: Dictionary = candidate.restore(checkpoint.reading_session, checkpoint.entry_id)
		if not restored.ok: return restored
	var saved: Dictionary = checkpoint.reading_session
	if saved.boundary not in ["line", "control"]: return _command_failure(&"scene_restore_boundary_unsupported")
	var frame := NarrativeCaptionLedger._scene_frame_view(saved.ledger.entry_contexts, saved.occurrence_id, checkpoint.entry_id)
	if not frame.ok or not _READING_TRAVERSAL._same(frame.value, checkpoint.frozen_context) \
			or checkpoint.transaction_id != frame.value.transaction_id \
			or (not entry_contexts.is_empty() and not _READING_TRAVERSAL._same(entry_contexts, saved.ledger.entry_contexts)):
		return _command_failure(&"reading_context_invalid")
	var programmes: Dictionary = selected.value.entries
	var programme: Dictionary = programmes.get(checkpoint.entry_id, {})
	if programme.is_empty(): return _command_failure(&"reading_entry_mismatch")
	if programme.content_version != checkpoint.content_version: return _command_failure(&"reading_catalogue_mismatch")
	var path := _ENTRY_MANIFEST.scene_timeline_path(selected.bundle.entry_manifest, checkpoint.entry_id)
	if path.is_empty(): return _command_failure(&"reading_entry_mismatch")
	if saved.boundary == "control":
		var markers: Array = programme.markers
		var compiled := DialogicRuntimeAdapter.compile_runtime_scene_programme(path, checkpoint.entry_id, markers)
		if not compiled.ok: return compiled
		var predecessor := DialogicRuntimeAdapter._scene_control_predecessor(saved, compiled.value, markers)
		if not predecessor.ok: return predecessor
	return {"ok": true, "value": {"candidate": candidate, "path": path}}

func stage_scene_reading_restore(checkpoint: Dictionary, operation_id: String, read_only_restore: bool = false) -> Dictionary:
	var expanded := _READING_SESSION.expanded_checkpoint_view(checkpoint) if checkpoint.is_read_only() \
		else _READING_SESSION.expand_player_checkpoint(checkpoint)
	if not expanded.ok: return expanded
	checkpoint = expanded.value
	if operation_id.strip_edges().is_empty() or not _scene_stage.is_empty() \
			or (not _scene_restore.is_empty() and not _scene_restore.get("confirmed", false)):
		return _command_failure(&"scene_restore_staging_invalid")
	if expanded.has("session"):
		checkpoint.reading_session = _READING_SESSION.retain_scene_reading(checkpoint.reading_session)
	READ_ONLY.freeze(checkpoint)
	var checked := prepare_scene_reading_candidate(expanded)
	if not checked.ok: return checked
	if checkpoint.reading_session.boundary == "control" and (_runtime_adapter == null \
			or not _runtime_adapter.has_method("scene_control_position_view")):
		return _command_failure(&"scene_restore_control_unproven")
	if has_active_playback() and not is_pause_restore_pending(): return _command_failure(&"narrative_playback_active")
	if is_pause_restore_pending():
		var staged := _stage_owned_pause_restore(checkpoint, true, read_only_restore)
		if not staged.ok: return staged
	_scene_restore = {"operation_id": operation_id, "read_only": read_only_restore, "checkpoint": checkpoint,
		"candidate": checked.value.candidate,
		"path": checked.value.path, "runtime": _runtime_adapter, "started": false,
		"in_call": false, "native_started": false, "proof": false, "confirmed": false}
	if is_pause_restore_pending():
		_scene_restore["pause_handle"] = _pause_restore.handle.duplicate()
	_reading_restore_pending = _scene_restore.checkpoint
	return {"ok": true}

func begin_scene_activation(operation_id: String) -> Dictionary:
	if _scene_restore.is_empty() or _scene_restore.operation_id != operation_id:
		return _command_failure(&"scene_activation_operation_invalid")
	if _scene_restore.has("failure"): return _scene_restore.failure
	if _scene_restore.confirmed: return validate_scene_activation(operation_id)
	if _scene_restore.started: return {"ok": true, "value": {"pending": true}}
	if _runtime_adapter == null or not _runtime_adapter.has_method("restore_scene_frontier") \
			or not _runtime_adapter.has_signal("reading_frontier_restored") \
			or not _runtime_adapter.has_signal("playback_start_failed"):
		return _command_failure(&"scene_restore_native_unavailable")
	for signal_name: String in ["reading_frontier_restored", "playback_start_failed"]:
		var callback := Callable(self, "_on_" + signal_name)
		if not _runtime_adapter.is_connected(signal_name, callback): _runtime_adapter.connect(signal_name, callback)
	_clear_scene_transition()
	_scene_restore.started = true
	_start_scene_restore_native(operation_id)
	if _scene_restore.has("failure"): return _scene_restore.failure
	return {"ok": true, "value": {"pending": not _scene_restore.confirmed}}

func _start_scene_restore_native(operation_id: String) -> void:
	if is_pause_restore_pending():
		var retired := _retire_suspended_playback(_pause_restore.handle)
		if not retired.ok:
			_fail_scene_activation(retired)
			return
		_pause_restore["cancelled"] = true
		if _runtime_adapter.has_active_playback() and is_inside_tree(): await get_tree().process_frame
	if _scene_restore.is_empty() or _scene_restore.operation_id != operation_id or not _scene_restore_current():
		_fail_scene_activation(_command_failure(&"scene_activation_changed"))
		return
	var styled := _prepare_witnessed_style()
	if not styled.get("ok", false):
		if not _scene_restore.is_empty() and _scene_restore.operation_id == operation_id:
			_fail_scene_activation(styled)
		return
	if _scene_restore.is_empty() or _scene_restore.operation_id != operation_id or not _scene_restore_current() \
			or _scene_restore.has("failure"):
		if not _scene_restore.is_empty() and _scene_restore.operation_id == operation_id:
			_fail_scene_activation(_command_failure(&"scene_activation_changed"))
		return
	_scene_control_audio_encounter = ""
	_skip_audio_pending = false
	var arrival_audio: Dictionary = apply_scene_arrival_audio(_scene_restore.get("arrival_audio_cues", []))
	if not arrival_audio.ok:
		_fail_scene_activation(arrival_audio)
		return
	_scene_restore.erase("arrival_audio_cues")
	_scene_restore.native_started = true
	_scene_restore.in_call = true
	var installed: Dictionary = _runtime_adapter.restore_scene_frontier(_scene_restore.candidate, _scene_restore.checkpoint)
	_scene_restore.in_call = false
	if not installed.get("ok", false):
		_fail_scene_activation(installed)
		return
	if _scene_restore.has("failure"): return
	if _scene_restore.proof: _confirm_scene_activation()

func _scene_restore_current() -> bool:
	if _scene_restore.is_empty() or _runtime_adapter != _scene_restore.runtime:
		return false
	var checkpoint: Dictionary = _scene_restore.checkpoint
	var captured: Dictionary = _scene_restore.candidate.capture_view(checkpoint.reading_session.frontier)
	return captured.get("ok", false) and _READING_TRAVERSAL._same(captured.value, checkpoint.reading_session) \
		and checkpoint.manifest_fingerprint == _ENTRY_MANIFEST.scene_registration_fingerprint()

func _fail_scene_activation(failure: Dictionary) -> void:
	if _scene_restore.is_empty() or _scene_restore.has("failure"): return
	READ_ONLY.freeze(failure)
	_scene_restore["failure"] = failure
	_scene_restore.confirmed = false
	scene_activation_failed.emit(_scene_restore.operation_id, failure)

func _confirm_scene_activation() -> void:
	if _scene_restore.is_empty() or _scene_restore.has("failure") or _scene_restore.in_call \
			or not _scene_restore.proof or _scene_restore.confirmed: return
	var captured := _capture_scene_restore_position()
	if not captured.get("ok", false) \
			or not _READING_TRAVERSAL._same(captured.value, _expected_scene_restore_position()):
		_fail_scene_activation(_command_failure(&"scene_activation_frontier_changed"))
		return
	var checkpoint: Dictionary = _scene_restore.checkpoint
	_reading_session = _scene_restore.candidate
	var frame: Dictionary = _reading_session.ledger.check_session_view(_reading_session.command_id,
		checkpoint.entry_id, _reading_session.scene_occurrence).value
	_active_entry = {"entry_id": checkpoint.entry_id, "token": "scene-restore:" + _scene_restore.operation_id,
		"stage": "scene", "execution_mode": &"canonical", "transaction_id": checkpoint.transaction_id,
		"content_version": checkpoint.content_version, "frozen_context": frame,
		"context_fingerprint": _scene_digest(frame), "path": _scene_restore.path,
		"label": checkpoint.entry_id, "used_fallback": false, "content_locale": "en", "suppress_first_speech": true}
	_reading_restore_pending = {}
	_pause_restore.clear()
	_scene_restore.confirmed = true
	scene_activation_confirmed.emit(_scene_restore.operation_id)

func validate_scene_activation(operation_id: String) -> Dictionary:
	if _scene_restore.is_empty() or _scene_restore.operation_id != operation_id \
			or not _scene_restore.confirmed or _scene_restore.has("failure") \
			or _scene_restore.in_call or not _scene_restore.proof or not _scene_restore_current() \
			or _reading_session != _scene_restore.candidate \
			or _active_entry.get("token") != "scene-restore:" + operation_id:
		return _command_failure(&"scene_activation_unconfirmed")
	var captured := _capture_scene_restore_position()
	if not captured.get("ok", false) or not _READING_TRAVERSAL._same(captured.value, _expected_scene_restore_position()):
		return _command_failure(&"scene_activation_frontier_changed")
	return {"ok": true}


func _expected_scene_restore_position() -> Dictionary:
	var reading: Dictionary = _scene_restore.checkpoint.reading_session
	return reading if reading.boundary == "control" else reading.frontier

func _capture_scene_restore_position() -> Dictionary:
	if not _scene_restore_current() or not is_instance_valid(_runtime_adapter):
		return _command_failure(&"scene_activation_changed")
	if _scene_restore.checkpoint.reading_session.boundary == "control":
		if not _runtime_adapter.has_method("scene_control_position_view"):
			return _command_failure(&"scene_restore_control_unproven")
		return _runtime_adapter.scene_control_position_view(_scene_restore.candidate)
	return _runtime_adapter.capture_reading_frontier()


func publish_scene_activation(operation_id: String) -> Dictionary:
	var checked := validate_scene_activation(operation_id)
	if not checked.ok: return checked
	if _scene_restore.get("published", false): return {"ok": true}
	_scene_restore["published"] = true
	if _scene_restore.get("arrival_presentation_checkpoint", false):
		get_node("/root/GameState").mark_scene_presentation_checkpoint_pending()
		_finish_scene_presentation_checkpoint.call_deferred()
	if _scene_restore.get("read_only", false) and not _scene_restore.checkpoint.is_empty():
		var restored_caption: Dictionary = _runtime_adapter.capture_reading_frontier()
		if restored_caption.get("ok", false):
			_scene_restore["restored_caption"] = {"token": _active_entry.get("token", ""),
				"caption_publication": restored_caption.value}
	scene_art_changed.emit()
	reading_session_changed.emit()
	return {"ok": true}


func is_reading_restore_staged() -> bool:
	return not _reading_restore_pending.is_empty()


func _on_reading_frontier_restored(result: Dictionary) -> void:
	if not _scene_restore.is_empty() and _scene_restore.get("native_started", false) and not _scene_restore.get("confirmed", false):
		if not result.get("ok", false): _fail_scene_activation(result)
		elif not _READING_TRAVERSAL._same(result.get("value"), _expected_scene_restore_position()):
			_fail_scene_activation(_command_failure(&"scene_activation_frontier_changed"))
		elif not _scene_restore.has("failure"):
			_scene_restore.proof = true
			if not _scene_restore.in_call: _confirm_scene_activation()
		return
	if _scene_stage.has("live_publication"):
		if not result.get("ok", false):
			_on_playback_start_failed(result, true)
		elif _scene_stage.get("installing", false):
			_scene_stage["frontier_restored"] = true
			if _scene_stage.get("install_in_call", false): return
			var adopted := _adopt_scene_target()
			if not adopted.ok: _on_playback_start_failed(adopted, true)
		return
	if not _scene_restore.is_empty() and _scene_restore.get("confirmed", false) \
			and _reading_session == _scene_restore.candidate:
		return
	if not result.get("ok", false):
		_on_playback_start_failed(result, true)
	elif has_reading_session() and _reading_session.family == "scene":
		_finish_scene_presentation_checkpoint()
	reading_session_changed.emit()


func _finish_scene_presentation_checkpoint() -> void:
	var game := get_node_or_null("/root/GameState")
	if game == null: return
	var saved: Dictionary = game.finish_scene_presentation_checkpoint()
	if not saved.ok: _on_playback_start_failed(saved, true)


func _on_reading_publication(result: Dictionary) -> void:
	_skip_audio_pending = false
	if not _scene_stage.is_empty():
		if not result.get("ok", false) and _scene_stage.has("live_publication"):
			_on_playback_start_failed(result, true)
		return
	if has_reading_session() and not result.get("ok", false):
		_on_playback_start_failed(result, true)
	elif has_reading_session() and _progression_phase != ProgressionPhase.NEXT_ACTIVE and not result.get("value", {}).get("duplicate", false):
		if _reading_session.family == "scene":
			var reconciled: Dictionary = _runtime_adapter.reconcile_scene_publication(_reading_session)
			if not reconciled.ok:
				_on_playback_start_failed(reconciled, true)
				return
			var game := get_node_or_null("/root/GameState")
			if game != null:
				var saved: Dictionary = game.finish_scene_presentation_checkpoint()
				if not saved.ok: _on_playback_start_failed(saved, true)
			return
		_reading_session.next_operation = {}


func has_active_playback() -> bool:
	if not _scene_restore.is_empty() and not _scene_restore.get("confirmed", false): return true
	return _has_physical_playback()


func _has_physical_playback() -> bool:
	if _reached_replay.has("surface"): return true
	return _start_in_progress or not (_ordinary_playback.is_empty() and _active_entry.is_empty()) \
		or (_runtime_adapter != null and _runtime_adapter.has_method("has_active_playback") and _runtime_adapter.has_active_playback())


func capture_pause_frontier(timeline_id: String = "") -> Dictionary:
	if _ordinary_playback.is_empty() == _active_entry.is_empty() or _start_in_progress or not _active_transaction.is_empty() or _restore_playback_started \
		or not _pending_resume_token.is_empty() or _runtime_adapter == null \
		or not _runtime_adapter.has_method("capture_pause_frontier"):
		return _command_failure(&"pause_frontier_unavailable")
	var owned_id: String = str(_ordinary_playback.get("timeline_id", _active_entry.get("entry_id", "")))
	if timeline_id == "hospital.faint" and not _hospital_reading_command.is_empty() \
			and _active_entry.get("token", "") == _hospital_reading_token:
		timeline_id = _reading_command_entry(_hospital_reading_command)
	if not timeline_id.is_empty() and owned_id != timeline_id:
		return _command_failure(&"pause_source_mismatch")
	if _mutation_gate != null:
		var guarded: Dictionary = _mutation_gate.guard_external(&"narrative_pause")
		if not guarded.get("ok", false): return guarded
	var captured: Dictionary = _capture_presentation_frontier()
	if not captured.get("ok", false): return captured
	captured.value.erase("paused")
	return {"ok": true, "code": &"ok", "value": captured.value}


func begin_suspend(handle: Dictionary) -> Dictionary:
	if not _computer_hold_frontier.is_empty(): return _pause_failure(&"computer_caption_held")
	if not _valid_pause_handle(handle): return _pause_failure(&"invalid_suspension_handle")
	if _pause_changing: return _pause_failure(&"narrative_suspended")
	if not _pause_handle.is_empty():
		if _pause_handle != handle: return _pause_failure(&"narrative_suspended")
		var state := get_state()
		if not state.get("ok", false): return state
		var live := capture_pause_frontier()
		var expected := _pause_frontier.duplicate()
		expected.erase("paused")
		if not live.get("ok", false) or live.value != expected:
			return _pause_failure(&"pause_source_changed")
		return _pause_success({"frontier_id": _pause_frontier_id()})
	var captured := capture_pause_frontier()
	if not captured.get("ok", false): return _pause_failure(captured.get("code", &"pause_frontier_unavailable"))
	var runtime_before: Dictionary = _capture_presentation_frontier()
	if not runtime_before.get("ok", false): return _pause_failure(&"pause_frontier_unavailable")
	_pause_handle = handle.duplicate()
	_pause_frontier = runtime_before.value
	_pause_changing = true
	var paused: Dictionary = _set_presentation_paused(true)
	var after := capture_pause_frontier()
	_pause_changing = false
	if not paused.get("ok", false) or not after.get("ok", false) or after.value != captured.value:
		return _pause_failure(&"pause_source_changed")
	return _pause_success({"frontier_id": _pause_frontier_id()})


func resume(handle: Dictionary) -> Dictionary:
	if _pause_changing or _pause_handle.is_empty() or handle != _pause_handle:
		return _pause_failure(&"invalid_suspension_handle")
	var current := capture_pause_frontier()
	var expected := _pause_frontier.duplicate()
	expected.erase("paused")
	if not current.get("ok", false) or current.value != expected:
		return _pause_failure(&"pause_source_changed")
	_pause_changing = true
	var restored: Dictionary = _set_presentation_paused(bool(_pause_frontier.paused))
	_pause_changing = false
	if not restored.get("ok", false): return _pause_failure(&"pause_resume_failed")
	_pause_handle = {}
	_pause_frontier = {}
	return _pause_success({"resumed": true})


func get_state() -> Dictionary:
	if _pause_handle.is_empty(): return _pause_success({"state": &"Active"})
	if _pause_changing: return _pause_failure(&"narrative_runtime_indeterminate")
	var current := capture_pause_frontier()
	var expected := _pause_frontier.duplicate()
	expected.erase("paused")
	if not current.get("ok", false) or current.value != expected:
		return _pause_failure(&"narrative_runtime_indeterminate")
	var physical: Dictionary = _capture_presentation_frontier()
	if not physical.get("ok", false) or not physical.value.get("paused", false):
		return _pause_failure(&"narrative_runtime_indeterminate")
	return _pause_success({"state": &"Suspended"})


func retire_suspended_source(handle: Dictionary) -> Dictionary:
	if _mutation_gate == null or not _mutation_gate.is_internal_owner_active(&"session_abandonment"):
		return _pause_failure(&"session_abandonment_custody_required")
	return _retire_suspended_playback(handle)


func _retire_suspended_playback(handle: Dictionary) -> Dictionary:
	if handle == _retired_pause_handle and _pause_handle.is_empty(): return _pause_success({"retired": true})
	if _pause_handle.is_empty() or handle != _pause_handle or _pause_changing:
		return _pause_failure(&"invalid_suspension_handle")
	if handle != _retired_pause_handle:
		var physical: Dictionary = _capture_presentation_frontier()
		var expected := _pause_frontier.duplicate()
		expected["paused"] = true
		if not physical.get("ok", false) or physical.value != expected:
			return _pause_failure(&"pause_source_changed")
		var had_hospital := not _hospital_reading_command.is_empty()
		var ordinary_id := str(_ordinary_playback.get("timeline_id", ""))
		_ordinary_playback.clear()
		_active_entry.clear()
		scene_art_changed.emit()
		_current_timeline_id = ""
		_current_timeline_context = {}
		_retired_pause_handle = handle.duplicate()
		_runtime_adapter.halt_with_error({"code": &"session_abandoned"})
		if had_hospital:
			retire_reading_session()
			ordinary_playback_retired.emit("hospital.faint")
		if not ordinary_id.is_empty():
			ordinary_playback_retired.emit(ordinary_id)
	var released: Dictionary = _set_presentation_paused(false)
	if not released.get("ok", false): return released
	_pause_handle.clear()
	_pause_frontier.clear()
	return _pause_success({"retired": true})

func begin_pause_restore(handle: Dictionary) -> Dictionary:
	if _mutation_gate == null or not _mutation_gate.guard_external(&"pause_restore").get("ok", false):
		return _pause_failure(&"pause_restore_unavailable")
	var state := get_state()
	if handle.is_empty() or handle != _pause_handle or not state.get("ok", false) \
			or state.value.state != &"Suspended":
		return _pause_failure(&"pause_source_changed")
	if not _pause_restore.is_empty() and not _pause_restore.get("applied", false):
		return _pause_failure(&"pause_restore_busy")
	_pause_restore = {"handle": handle.duplicate(), "plan": {}, "semantic": false,
		"staged": false, "finalized": false, "cancelled": false, "applied": false}
	return _pause_success({"staged": true})


func is_pause_restore_pending() -> bool:
	return not _pause_restore.is_empty() and not _pause_restore.get("applied", false)


func validate_scene_pause_restore_handle(handle: Dictionary) -> Dictionary:
	if not is_pause_restore_pending() or _pause_restore.get("cancelled", false) \
			or handle.is_empty() or handle != _pause_restore.handle or handle != _pause_handle or _pause_changing:
		return _pause_failure(&"pause_source_changed")
	var physical := _capture_presentation_frontier()
	var expected := _pause_frontier.duplicate()
	expected["paused"] = true
	if not physical.get("ok", false) or physical.value != expected:
		return _pause_failure(&"pause_source_changed")
	return _pause_success({"suspended": true})


func _stage_owned_pause_restore(plan: Dictionary, semantic: bool, trusted_load: bool) -> Dictionary:
	if not is_pause_restore_pending() or _pause_restore.cancelled:
		return _pause_failure(&"pause_restore_unavailable")
	if not trusted_load and (_mutation_gate == null or not _mutation_gate.is_internal_owner_active(&"restore")):
		return _pause_failure(&"pause_restore_unavailable")
	if _pause_changing or _pause_handle != _pause_restore.handle:
		return _pause_failure(&"pause_source_changed")
	var physical: Dictionary = _capture_presentation_frontier()
	var expected := _pause_frontier.duplicate()
	expected["paused"] = true
	if not physical.get("ok", false) or physical.value != expected:
		return _pause_failure(&"pause_source_changed")
	_pause_restore.plan = plan
	_pause_restore.semantic = semantic
	_pause_restore.staged = true
	return _pause_success({"staged": true})


func cancel_pause_restore(handle: Dictionary) -> Dictionary:
	if not is_pause_restore_pending() or _pause_restore.handle != handle or _pause_restore.cancelled \
			or handle != _pause_handle or not get_state().get("ok", false):
		return _pause_failure(&"pause_source_changed")
	_pause_restore.clear()
	return _pause_success({"cancelled": true})


func complete_pause_restore(handle: Dictionary) -> Dictionary:
	if not handle.is_empty() and _scene_restore.get("pause_handle") == handle:
		if not _pause_handle.is_empty() or not _pause_restore.is_empty() \
				or not _scene_restore.get("published", false):
			return _pause_failure(&"pause_restore_unavailable")
		var activated := validate_scene_activation(str(_scene_restore.operation_id))
		if not activated.get("ok", false): return activated
		return _pause_success({"restored": true})
	return _pause_failure(&"pause_restore_unavailable")


func _pause_frontier_id() -> String:
	return "dialogic:%s:%d:%d" % [_pause_frontier.request_id, _pause_frontier.generation, _pause_frontier.event_index]


static func _valid_pause_handle(handle: Dictionary) -> bool:
	var keys := handle.keys()
	keys.sort()
	return keys == ["generation", "handle_id", "holder", "reason"] \
		and typeof(handle.generation) == TYPE_INT and handle.generation > 0 \
		and typeof(handle.handle_id) == TYPE_STRING and not handle.handle_id.strip_edges().is_empty() \
		and typeof(handle.holder) == TYPE_STRING_NAME and not String(handle.holder).strip_edges().is_empty() \
		and handle.reason == &"universal_pause" and typeof(handle.reason) == TYPE_STRING_NAME


static func _pause_success(value: Dictionary) -> Dictionary:
	return {"ok": true, "code": &"ok", "value": value}


static func _pause_failure(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "value": null}


func acknowledge_signal(signal_id: String, payload: Dictionary) -> Dictionary:
	if not _reached_replay.is_empty():
		return _playback_failure(&"rehearsal_commit_denied", "direct replay cannot commit commands")
	if _active_entry.is_empty():
		return _playback_failure(&"no_active_entry", "no semantic entry is active")
	var token := str(payload.get("playback_token", ""))
	if token != str(_active_entry["token"]):
		return _playback_failure(&"stale_playback_token", "%s is not the active playback token" % token)
	var document := _ensure_entry_document()
	if not document.get("ok", false):
		return document
	var entry_id := str(_active_entry["entry_id"])
	var stage := StringName(str(_active_entry["stage"]))
	var validated: Dictionary = _ENTRY_MANIFEST.validate_signal(document["value"], entry_id, stage, signal_id, payload)
	if not validated.get("ok", false):
		return validated
	if _active_entry["execution_mode"] == &"rehearsal":
		return _playback_failure(&"rehearsal_commit_denied",
			"a rehearsal playback may not commit %s" % signal_id)
	var receipt_id := str(payload.get("receipt_id", ""))
	var emitted: Dictionary = _CANONICAL_JSON.stringify({"payload": payload, "signal_id": signal_id})
	if not emitted.get("ok", false):
		return _playback_failure(&"payload_not_canonical", str(emitted.get("message", "")))
	var fingerprint := str(emitted["value"]).sha256_text()
	if _signal_receipts.has(receipt_id):
		var stored: Dictionary = _signal_receipts[receipt_id]
		if str(stored["fingerprint"]) == fingerprint:
			return {"ok": true, "code": &"acknowledged", "value": {"duplicate": true},
				"receipt": (stored["receipt"] as Dictionary).duplicate()}
		return _playback_failure(&"duplicate_transaction_conflict", receipt_id)
	if _signal_command_port == null:
		return _playback_failure(&"signal_command_port_not_configured",
			"configure_signal_command_port must install the state owner first")
	var committed: Variant = _signal_command_port.call(&"commit_signal",
		entry_id, stage, signal_id, payload, _active_entry["execution_mode"])
	if typeof(committed) != TYPE_DICTIONARY or not (committed as Dictionary).get("ok", false):
		if _runtime_adapter != null and _runtime_adapter.has_method("set_paused"):
			_runtime_adapter.set_paused(true)
		if typeof(committed) == TYPE_DICTIONARY:
			return committed
		return _playback_failure(&"signal_command_failed", signal_id)
	var receipt := {
		"receipt_id": receipt_id,
		"entry_id": entry_id,
		"signal_id": signal_id,
		"stage": str(stage),
		"playback_token": token,
	}
	_signal_receipts[receipt_id] = {"fingerprint": fingerprint, "receipt": receipt.duplicate()}
	return {"ok": true, "code": &"acknowledged", "value": {"duplicate": false}, "receipt": receipt}


func abort_current_entry(code: StringName) -> Dictionary:
	if _active_entry.is_empty():
		return _playback_failure(&"no_active_entry", "no semantic entry is active")
	var entry := _active_entry
	_active_entry = {}
	_clear_scene_transition()
	if not _hospital_reading_command.is_empty() and entry.get("token") == _hospital_reading_token:
		retire_reading_session()
		ordinary_playback_retired.emit("hospital.faint")
	scene_art_changed.emit()
	if _runtime_adapter != null and _runtime_adapter.has_method("halt_with_error"):
		_runtime_adapter.halt_with_error({"ok": false, "code": &"entry_aborted",
			"message": String(code), "details": {}})
	return {"ok": true, "code": &"aborted", "value": {}, "receipt": {
		"entry_id": str(entry["entry_id"]),
		"playback_token": str(entry["token"]),
		"completion_kind": &"aborted",
		"reason_code": code,
	}}


func _on_runtime_timeline_ended() -> void:
	if not _active_entry.is_empty():
		var entry := _active_entry
		_active_entry = {}
		if has_reading_session() and _reading_session.latest_entry == entry.entry_id:
			_reading_session.completed(entry.entry_id)
			reading_session_changed.emit()
		scene_art_changed.emit()
		var intent := {
			"entry_id": str(entry["entry_id"]),
			"transaction_id": str(entry["transaction_id"]),
			"stage": str(entry["stage"]),
			"playback_token": str(entry["token"]),
			"context_fingerprint": str(entry["context_fingerprint"]),
			"execution_mode": StringName(entry["execution_mode"]),
			"completion_kind": &"natural_end",
		}
		if str(entry.entry_id).begins_with("hospital.faint.day") and entry.execution_mode == &"canonical":
			if _hospital_reading_command.is_empty() or str(entry.token) != _hospital_reading_token \
					or entry.entry_id != _reading_command_entry(_hospital_reading_command):
				narrative_validation_failed.emit(_command_failure(&"hospital_reading_completion_untrusted"))
				return
			var command := _hospital_reading_command
			READ_ONLY.freeze(command)
			_hospital_reading_token = ""
			_hospital_reading_completed = true
			hospital_reading_finished.emit(command, {"timeline_id": "hospital.faint", "context": command.context})
		elif _playback_completion_port != null:
			_playback_completion_port.call(&"complete_entry", intent)
		else:
			narrative_validation_failed.emit({"ok": false,
				"code": &"playback_completion_port_not_configured",
				"message": "a semantic entry completed with no configured completion port",
				"details": {"entry_id": str(entry["entry_id"])}})
		return
	if _ordinary_playback.is_empty():
		return
	var finished_id := str(_ordinary_playback.timeline_id)
	var context: Dictionary = _ordinary_playback.context
	_ordinary_playback = {}
	scene_art_changed.emit()
	_current_timeline_id = ""
	_current_timeline_context = {}
	timeline_finished.emit(finished_id, {"timeline_id": finished_id, "context": context})


func _on_runtime_signal_event(argument: Variant) -> void:
	if not _reached_replay.is_empty():
		return
	if typeof(argument) == TYPE_DICTIONARY and str((argument as Dictionary).get("kind", "")) in _RUNTIME_EVENT_KINDS:
		var kind := str((argument as Dictionary)["kind"])
		if kind == "effect_transaction" or kind == "variable_transaction":
			_handle_narrative_transaction(kind, argument as Dictionary)
		return
	var failure := {"ok": false, "code": &"invalid_runtime_event", "message": "unregistered signal payload", "details": {"argument": argument}}
	_on_playback_start_failed(failure, true)
	narrative_validation_failed.emit(failure)


func _playback_failure(code: StringName, message: String) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": {}}


var _scene_playable: Dictionary = {}
var _scene_playable_busy := false

func commit_scene_playable(event: Dictionary, prepared: Dictionary, lease: String) -> Dictionary:
	if _scene_playable_busy or _scene_stage_busy or _scene_stage_fatal \
			or not _scene_stage.is_empty() \
			or not is_instance_valid(_mutation_gate) or not _mutation_gate.is_lease_active(&"causal_transaction", lease) \
			or not _scene_event_context_provider.is_valid():
		return _command_failure(&"scene_playable_unavailable")
	var owner: Object = _scene_event_context_provider.get_object()
	if not is_instance_valid(owner) or not owner.has_method("_validate_scene_playable_source"):
		return _command_failure(&"scene_playable_unavailable")
	_scene_playable_busy = true
	var result := _commit_scene_playable_owned(event, prepared, lease, owner)
	_scene_playable_busy = false
	if result.get("committed", false) and not result.get("ok", false): _scene_stage_fatal = true
	return result

func _commit_scene_playable_owned(event: Dictionary, prepared: Dictionary, lease: String, owner: Object) -> Dictionary:
	var departing: bool = event.is_empty()
	if _scene_playable.is_empty():
		READ_ONLY.freeze(prepared)
		if not has_reading_session() or _reading_session.family != "scene" or _reading_session.boundary != ("control" if departing else "line") \
				or not prepared.get("source_context") is Dictionary or not prepared.get("source_input") is Dictionary:
			return _command_failure(&"scene_playable_source_invalid")
		var source: Dictionary = prepared.source_context.checkpoint
		var captured := _reading_checkpoint_view()
		if not captured.ok or not _READING_TRAVERSAL._same(captured.value, source):
			return _command_failure(&"scene_playable_source_invalid")
		var held: Dictionary = _runtime_adapter.hold_scene_source(_reading_session)
		if not held.ok: return held
		var native: Dictionary = _runtime_adapter.retain_scene_source(_reading_session)
		if not native.ok: return native
		var planned: Dictionary = _reading_session.scene_control_continuation_view() if departing else \
			_reading_session.prepare_scene_next(source.reading_session.frontier, func(_beat: Dictionary) -> bool: return false)
		if not planned.ok: return planned
		var plan: Dictionary = planned.value
		if plan.path.size() != 1 or not plan.traversed_captions.is_empty() \
				or plan.destination.kind != ("line" if departing else "control") \
				or plan.destination.program_index != source.reading_session.program_index + 1:
			return _command_failure(&"scene_playable_edge_invalid")
		var node: Dictionary = _reading_session._scene_nodes[_reading_session.latest_entry][plan.destination.program_index]
		if not departing and (node.get("marker_id") != event.get("event_id") or event.get("kind") != "challenge.playable"):
			return _command_failure(&"scene_playable_edge_invalid")
		var candidate: Dictionary = _reading_session._fork_scene_transition(plan)
		if not candidate.ok: return candidate
		var target_checkpoint := source.merged({"reading_session": candidate.value.reading}, true)
		var scene: Dictionary = {}
		var presentation_autosave := false
		if departing:
			scene = prepared.source_input.scene.duplicate()
			var art_owner := preload("res://scripts/data/ArtManifest.gd")
			var previous: Dictionary = scene.get("presentation", {})
			if previous.is_empty() and not node.get("presentation_commands", []).is_empty():
				previous = art_owner.make_scene_presentation(scene.entry_id)
			var visual := art_owner.apply_presentation_commands(node.get("presentation_commands", []), previous)
			if not visual.ok: return visual
			if not visual.value.state.is_empty(): scene["presentation"] = visual.value.state
			presentation_autosave = visual.value.autosave
			for cue: Dictionary in node.get("audio_cues", []):
				if cue.kind == "music": scene["music_plan_id"] = cue.id
			READ_ONLY.freeze(scene)
		_scene_playable = {"native_token": native.value, "scene": scene, "checkpoint": target_checkpoint,
			"event": event, "prepared": prepared, "source_session": _reading_session,
			"source_entry": _active_entry.duplicate(), "runtime": _runtime_adapter,
			"candidate": candidate.value.candidate, "lease": lease, "owner": owner,
			"presentation_autosave": presentation_autosave}
	else:
		if not _READING_TRAVERSAL._same(_scene_playable.event, event) \
				or not _READING_TRAVERSAL._same(_scene_playable.prepared, prepared) or _scene_playable.owner != owner:
			return _command_failure(&"scene_playable_retry_mismatch")
		_scene_playable.lease = lease
	if not _scene_playable_current(): return _command_failure(&"scene_playable_source_changed")
	var checkpoint: Dictionary = _scene_playable.checkpoint
	if departing:
		var candidate: RefCounted = _scene_playable.candidate
		var source_token: RefCounted = _scene_playable.native_token
		var arrival_cues: Array = candidate._scene_nodes[candidate.latest_entry][checkpoint.reading_session.program_index].get("audio_cues", [])
		var audio: Dictionary = apply_scene_arrival_audio(arrival_cues)
		if not audio.ok: return {"ok": false, "code": audio.code, "committed": true}
		_reading_session = candidate
		var continued: Dictionary = _runtime_adapter.install_scene_continuation(candidate, checkpoint, source_token)
		if not continued.get("ok", false):
			return {"ok": false, "code": continued.get("code", &"scene_continuation_native_refused"), "committed": true}
		var scene: Dictionary = _scene_playable.scene
		var presentation_autosave: bool = _scene_playable.presentation_autosave
		_scene_playable = {}
		return {"ok": true, "value": {"checkpoint": checkpoint, "scene": scene, "presentation_autosave": presentation_autosave}}
	var installed: Dictionary = _runtime_adapter.install_scene_control(_scene_playable.candidate,
		checkpoint.reading_session, _scene_playable.native_token)
	if not installed.get("ok", false):
		return {"ok": false, "code": &"scene_playable_native_refused", "committed": true}
	if not _READING_TRAVERSAL._same(installed.value, checkpoint.reading_session):
		return {"ok": false, "code": &"scene_playable_native_mismatch", "committed": true}
	_reading_session = _scene_playable.candidate
	_scene_playable = {}
	return {"ok": true, "value": {"checkpoint": checkpoint}}

func _scene_playable_current() -> bool:
	if _scene_playable.is_empty() or not _mutation_gate.is_lease_active(&"causal_transaction", _scene_playable.lease) \
			or _runtime_adapter != _scene_playable.runtime or _reading_session != _scene_playable.source_session \
			or not _READING_TRAVERSAL._same(_active_entry, _scene_playable.source_entry): return false
	var owner: Dictionary = _scene_playable.owner.call("_validate_scene_playable_source")
	if not owner.get("ok", false): return false
	var native: Dictionary = _runtime_adapter.validate_scene_source(_scene_playable.native_token, _reading_session)
	if not native.ok: return false
	var candidate: Dictionary = _scene_playable.candidate.capture_view(_scene_playable.checkpoint.reading_session.frontier)
	return candidate.ok \
		and _READING_TRAVERSAL._same(candidate.value, _scene_playable.checkpoint.reading_session)


var _scene_event_port: RefCounted
var _scene_event_session_validator: Callable
var _scene_event_context_provider: Callable
var _scene_event_dispatching := false

func configure_scene_event_port(port: RefCounted, session_validator: Callable, context_provider: Callable) -> Dictionary:
	if port == null or not port.has_method("dispatch") or not session_validator.is_valid() or not context_provider.is_valid():
		return _command_failure(&"event_dependency_invalid")
	if _scene_event_port != null and (_scene_event_port != port or _scene_event_session_validator != session_validator or _scene_event_context_provider != context_provider):
		return _command_failure(&"event_already_configured")
	_scene_event_port = port
	_scene_event_session_validator = session_validator
	_scene_event_context_provider = context_provider
	return {"ok": true}

func dispatch_scene_event(live_session: Dictionary, envelope: Dictionary) -> Dictionary:
	if _scene_event_port == null or not _scene_event_session_validator.is_valid() or _scene_event_dispatching:
		return _command_failure(&"event_dependency_invalid")
	var admitted: Dictionary = _scene_event_session_validator.call(live_session)
	if not admitted.get("ok", false): return admitted
	var context: Dictionary = _scene_event_context_provider.call()
	if not context.get("ok", false): return context
	if envelope.get("playback_token") != context.value.playback_token:
		return _command_failure(&"event_stale_token")
	var current_scene: bool = typeof(envelope.get("schema_version")) == TYPE_INT and envelope.schema_version == 2
	if not current_scene and not _runtime_adapter.has_method("dispatch_scene_event_acknowledged"):
		return _command_failure(&"event_dependency_invalid")
	_scene_event_dispatching = true
	var transitioning: bool = current_scene and envelope.get("kind") == "scene.transition" and _begin_scene_transition()
	var result: Dictionary
	if current_scene:
		result = _scene_event_port.dispatch(envelope)
	else:
		result = _runtime_adapter.dispatch_scene_event_acknowledged(
			envelope, Callable(_scene_event_port, "dispatch"))
	_scene_event_dispatching = false
	if result.get("ok", false) and envelope.get("kind") == "challenge.playable" \
			and not result.get("duplicate", false) and not result.get("found", false):
		reading_session_changed.emit()
	if result.get("committed", false) and not result.get("ok", false):
		_mutation_gate.latch_fatal({"source": &"scene_event", "phase": &"acknowledgement",
			"code": result.get("code", &"event_ack_interrupted"), "details": {"committed": true}})
	if transitioning and (not result.get("ok", false) or result.get("duplicate", false) or result.get("found", false)):
		_clear_scene_transition()
	return result

func request_scene_marker_step(expected: Dictionary) -> Dictionary:
	var current := _line_presentation_context(expected)
	if not current.get("ok", false): return current
	var marker := capture_scene_pending_marker()
	if not marker.get("ok", false): return marker
	var caption_scoped: bool = marker.value.kind == "challenge.playable" and _scene_caption_challenge_end().get("ok", false)
	var game: Object = _scene_event_context_provider.get_object()
	var resolved: Dictionary = game.capture_resolved_scene_marker()
	if not resolved.get("ok", false): return resolved
	var admitted: Dictionary = game.advance_scene_registered_marker(_scene_playable.get("event", {}))
	if not admitted.get("ok", false) or not caption_scoped or not resolved.value.is_empty(): return admitted
	return game.continue_optional_scene_challenge()

func _admit_caption_challenge_on_open() -> Dictionary:
	if not has_reading_session() or _reading_session.family != "scene" or _reading_session.boundary != "line":
		return {"ok": true}
	if not _scene_caption_challenge_end().get("ok", false): return {"ok": true}
	var resolved: Dictionary = _scene_event_context_provider.get_object().capture_resolved_scene_marker()
	if not resolved.get("ok", false): return resolved
	if not resolved.value.is_empty(): return {"ok": true}
	var current := _line_presentation_context()
	if not current.ok: return current
	var revealed: Dictionary = _runtime_adapter.reveal_current_line(true)
	if not revealed.ok: return revealed
	if not _line_presentation_context(current).get("ok", false): return _command_failure(&"presentation_frontier_changed")
	var acknowledged := _acknowledge_next_source(current)
	if not acknowledged.ok: return acknowledged
	return _scene_event_context_provider.get_object().advance_scene_registered_marker(_scene_playable.get("event", {}))

func _scene_caption_challenge_end() -> Dictionary:
	if not has_reading_session() or _reading_session.family != "scene" or _reading_session.boundary not in ["line", "control"]:
		return _command_failure(&"scene_marker_unavailable")
	var source: Dictionary = _runtime_adapter._scene_source_boundary(_reading_session)
	if not source.get("ok", false): return source
	var reading: Dictionary = source.value.reading
	var index: int = int(reading.program_index) + (1 if reading.boundary == "line" else 0)
	var programme: Dictionary = _reading_session._scene_tables.entries[reading.entry_id]
	return _adjacent_challenge_end(_reading_session._scene_nodes[reading.entry_id], programme.markers, index, source.value.marker)

static func _adjacent_challenge_end(nodes: Array, markers: Array, index: int, playable: Dictionary) -> Dictionary:
	if playable.get("kind") != "challenge.playable" or index < 1 or index + 1 >= nodes.size() \
			or nodes[index].get("marker_id") != playable.get("marker_id") \
			or nodes[index - 1].get("kind") != "caption" or nodes[index - 1].get("line_id") != playable.get("after_line_id") \
			or nodes[index + 1].get("kind") != "control":
		return {"ok": false, "code": &"scene_marker_unavailable"}
	for marker: Dictionary in markers:
		if marker.marker_id == nodes[index + 1].marker_id and marker.kind == "challenge.end" \
				and marker.payload == playable.payload and marker.after_line_id == playable.after_line_id:
			return {"ok": true, "value": marker}
	return {"ok": false, "code": &"scene_marker_unavailable"}

func capture_scene_pending_marker(include_control: bool = true) -> Dictionary:
	if not has_reading_session() or _reading_session.family != "scene" or _reading_session.boundary not in ["line", "control"] \
			or is_computer_caption_held() or not _runtime_adapter.is_current_line_complete():
		return _command_failure(&"scene_marker_unavailable")
	if _reading_session.boundary == "control":
		if not include_control: return _command_failure(&"scene_marker_unavailable")
		var held := capture_scene_challenge_control()
		if not held.ok: return held
		return _scene_caption_challenge_end()
	var source: Dictionary = _runtime_adapter._scene_source_boundary(_reading_session)
	if not source.get("ok", false): return source
	if source.value.marker.kind not in ["passage.finish", "scene.transition", "challenge.playable", "challenge.end", "contact.enter", "contact.return", "thought.pass", "thought.options", "challenge.recall"]:
		return _command_failure(&"scene_marker_unavailable")
	return {"ok": true, "value": source.value.marker}

func project_scene_optional_frontier(guard_mutation: bool = true) -> Dictionary:
	if not has_reading_session() or _reading_session.family != "scene" or _reading_session.boundary != "control":
		return _command_failure(&"scene_challenge_control_required")
	if guard_mutation and is_computer_caption_held(): return _command_failure(&"computer_caption_held")
	if not _pause_handle.is_empty() or _pause_changing or is_pause_restore_pending() \
			or not _active_transaction.is_empty() or (is_inside_tree() and get_tree().paused) \
			or not _scene_event_context_provider.is_valid(): return _command_failure(&"narrative_suspended")
	if guard_mutation:
		if _mutation_gate == null: return _command_failure(&"narrative_suspended")
		var guarded: Dictionary = _mutation_gate.guard_external(&"scene_challenge_continuation")
		if not guarded.get("ok", false): return guarded
	if not _computer_hold_frontier.is_empty() and (_computer_hold_changing or not _computer_frontier_matches(true)):
		return _command_failure(&"computer_source_changed")
	if _active_entry.get("execution_mode") != &"canonical" or not can_capture_reading_checkpoint():
		return _command_failure(&"scene_challenge_control_required")
	var projected: Dictionary = _runtime_adapter.project_scene_control_frontier(_reading_session)
	if not projected.ok: return projected
	projected.value["kind"] = "scene_optional_control"
	projected.value["token"] = str(_active_entry.token)
	return projected

func capture_scene_optional_frontier(guard_mutation: bool = true) -> Dictionary:
	var projected := project_scene_optional_frontier(guard_mutation)
	if not projected.ok: return projected
	var held := capture_scene_challenge_control()
	if not held.get("ok", false): return held
	if project_scene_optional_frontier(guard_mutation) != projected:
		return _command_failure(&"presentation_frontier_changed")
	return projected

func capture_scene_challenge_control() -> Dictionary:
	var guard := _check_scene_event_boundary()
	if not guard.ok: return guard
	if _reading_session.family != "scene" or _reading_session.boundary != "control":
		return _command_failure(&"scene_challenge_control_required")
	if not can_capture_reading_checkpoint(): return _command_failure(&"reading_frontier_unavailable")
	var held: Dictionary = _runtime_adapter.scene_control_position_view(_reading_session)
	if not held.ok: return held
	var nodes: Array = _reading_session._scene_nodes.get(_reading_session.latest_entry, [])
	var index: int = _reading_session.scene_index
	if index < 0 or index >= nodes.size() or not nodes[index].get("marker_id") is String:
		return _command_failure(&"scene_challenge_control_required")
	return {"ok": true, "value": {"marker_id": nodes[index].marker_id}}

func _check_scene_event_boundary() -> Dictionary:
	if not _computer_hold_frontier.is_empty() and (_computer_hold_changing or not _computer_frontier_matches(true)):
		return _command_failure(&"computer_source_changed")
	if not has_reading_session() or _reading_session.family not in ["solo", "scene"] or (_reading_session.boundary != "line" and not (_reading_session.family == "scene" and _reading_session.boundary == "control")) \
			or _active_entry.is_empty() or _active_entry.get("execution_mode") != &"canonical" \
			or not _pause_handle.is_empty() or _pause_changing or _progression_phase == ProgressionPhase.NEXT_ACTIVE \
			or not _active_transaction.is_empty() or not _reading_restore_pending.is_empty():
		return _command_failure(&"event_presentation_held")
	return {"ok": true}

func capture_scene_event_boundary() -> Dictionary:
	return _scene_event_boundary(true)

func matches_scene_event_checkpoint(expected: Dictionary) -> bool:
	var boundary := _scene_event_boundary(false)
	return boundary.ok and _READING_TRAVERSAL._same(boundary.value.checkpoint, expected)

func _scene_event_boundary(detach_checkpoint: bool) -> Dictionary:
	var guard := _check_scene_event_boundary()
	if not guard.ok: return guard
	var captured := capture_reading_checkpoint(false) if detach_checkpoint else _reading_checkpoint_view()
	if not captured.ok: return captured
	var checkpoint: Dictionary = captured.value
	var reading: Dictionary = checkpoint.reading_session
	var anchor_frontier: Dictionary = reading.frontier
	if reading.boundary == "control":
		var native: Dictionary = _runtime_adapter.capture_reading_frontier()
		if not native.ok: return native
		anchor_frontier = native.value
	return {"ok": true, "value": {"checkpoint": checkpoint, "playback_token": str(_active_entry.token),
		"anchor": {"session_id": reading.occurrence_id if _reading_session.family == "scene" else reading.ledger.session_token,
			"entry_id": checkpoint.entry_id, "content_version": checkpoint.content_version,
			"catalogue_fingerprint": reading.registration_sha256 if _reading_session.family == "scene" else reading.catalogue_fingerprint,
			"publication_id": anchor_frontier.publication_id, "line_id": anchor_frontier.line_id}}}

func validate_live_scene_event_anchor(anchor: Dictionary, checkpoint: Dictionary) -> Dictionary:
	if not has_reading_session() or _reading_session.family != "scene":
		return _command_failure(&"event_anchor_invalid")
	var current := _scene_event_boundary(false)
	if not current.ok: return current
	if not _READING_TRAVERSAL._same(anchor, current.value.anchor) \
			or not _READING_TRAVERSAL._same(checkpoint, current.value.checkpoint):
		return _command_failure(&"event_anchor_invalid")
	var anchors: Array[Dictionary] = [anchor]
	return _reading_session.validate_scene_event_anchors(anchors)

func validate_scene_event_anchor(anchor: Dictionary, checkpoint: Dictionary) -> Dictionary:
	return validate_scene_event_anchors([anchor], checkpoint)

func validate_scene_event_anchors(anchors: Array[Dictionary], checkpoint: Dictionary) -> Dictionary:
	var reading: Variant = checkpoint.get("reading_session")
	if checkpoint.get("stage") == "scene" and (not reading is Dictionary or reading.get("schema_version") != 5):
		var expanded := _READING_SESSION.expanded_checkpoint_view(checkpoint)
		if not expanded.ok: return expanded
		return expanded.session.validate_scene_event_anchors(anchors)
	if reading is Dictionary and typeof(reading.get("schema_version")) == TYPE_INT and reading.schema_version == 5:
		return _validate_scene5_event_anchors(anchors, checkpoint)
	for anchor: Dictionary in anchors:
		var checked := _validate_solo_event_anchor(anchor, checkpoint)
		if not checked.ok: return checked
	return {"ok": true}

func _validate_solo_event_anchor(anchor: Dictionary, checkpoint: Dictionary) -> Dictionary:
	var catalogue := _reading_catalogue_for_entry(str(anchor.entry_id))
	if catalogue == null or catalogue.family != "solo" \
			or catalogue.fingerprint != anchor.catalogue_fingerprint \
			or not catalogue.catalogue.has(anchor.entry_id) \
			or catalogue.catalogue[anchor.entry_id].content_version != anchor.content_version:
		return _command_failure(&"event_anchor_catalogue_mismatch")
	if catalogue.catalogue_schema_version != 1: return _command_failure(&"event_anchor_catalogue_mismatch")
	var known_line := false
	for line: Dictionary in catalogue.catalogue[anchor.entry_id].lines:
		if line.line_id == anchor.line_id: known_line = true
	if not known_line: return _command_failure(&"event_anchor_invalid")
	var ledger: Dictionary = checkpoint.get("reading_session", {}).get("ledger", {})
	if ledger.get("session_token") == anchor.session_id:
		if checkpoint.reading_session.get("catalogue_fingerprint") != anchor.catalogue_fingerprint:
			return _command_failure(&"event_anchor_catalogue_mismatch")
		for caption: Dictionary in ledger.get("captions", []):
			if caption.get("publication_id") == anchor.publication_id \
					and caption.get("beat", {}).get("owning_entry_id") == anchor.entry_id \
					and caption.get("beat", {}).get("line_id") == anchor.line_id:
				return {"ok": true}
		return _command_failure(&"event_anchor_invalid")
	return {"ok": true}

func _validate_scene5_event_anchors(anchors: Array[Dictionary], checkpoint: Dictionary) -> Dictionary:
	if anchors.is_empty(): return {"ok": true}
	var shape: Dictionary = _READING_SESSION.validate_scene_anchor_shape(anchors[0])
	if not shape.ok: return shape
	var candidate := _READING_SESSION.new()
	var configured: Dictionary = candidate.configure_scene()
	if not configured.ok: return configured
	var restored: Dictionary = candidate.restore(checkpoint.reading_session, str(checkpoint.get("entry_id", "")))
	if not restored.ok: return restored
	return candidate.validate_scene_event_anchors(anchors)


var _admitting_frontier: Dictionary = {}

func _acknowledge_next_source(frontier: Dictionary) -> Dictionary:
	if _progression_phase != ProgressionPhase.NEXT_ADMITTING:
		return acknowledge_current_line_presentation(frontier)
	_progression_phase = ProgressionPhase.NEXT_ACKNOWLEDGING
	var result := _record_line_presentation(frontier)
	_progression_phase = ProgressionPhase.NEXT_ADMITTING
	return result

var _computer_hold_host: WeakRef
var _computer_hold_session: RefCounted
var _computer_hold_frontier: Dictionary = {}
var _computer_hold_changing := false

func is_computer_caption_held() -> bool:
	return _computer_hold_host != null and is_instance_valid(_computer_hold_host.get_ref()) \
		and _computer_hold_session != null and _computer_hold_session == _reading_session

func _computer_frontier_matches(paused: bool) -> bool:
	if _computer_hold_frontier.is_empty() or not is_computer_caption_held(): return false
	var expected := _computer_hold_frontier.duplicate()
	expected.paused = paused
	var current: Dictionary = _capture_presentation_frontier()
	return current.get("ok", false) and current.value == expected

func _clear_computer_hold() -> void:
	_computer_hold_host = null
	_computer_hold_session = null
	_computer_hold_frontier = {}

func hold_computer_captions(host: Node) -> Dictionary:
	if not is_instance_valid(host) or not has_reading_session() or _reading_session.family != "scene":
		return _command_failure(&"computer_source_unavailable")
	if _computer_hold_changing or not _pause_handle.is_empty() or _pause_changing or is_pause_restore_pending():
		return _command_failure(&"narrative_suspended")
	if _mutation_gate == null: return _command_failure(&"computer_source_unavailable")
	var guarded: Dictionary = _mutation_gate.guard_external(&"scene_computer")
	if not guarded.get("ok", false): return guarded
	if not _computer_hold_frontier.is_empty():
		if _computer_hold_host.get_ref() != host or not _computer_frontier_matches(true):
			return _command_failure(&"computer_source_changed")
		return {"ok": true}
	var admitted: Dictionary = capture_pause_frontier()
	if not admitted.get("ok", false): return admitted
	var before: Dictionary = _capture_presentation_frontier()
	if not before.get("ok", false): return before
	_computer_hold_host = weakref(host)
	_computer_hold_session = _reading_session
	_computer_hold_frontier = before.value
	_computer_hold_changing = true
	var held: Dictionary = _set_presentation_paused(true)
	var exact := _computer_frontier_matches(true)
	if held.get("ok", false) and exact:
		_computer_hold_changing = false
		computer_hold_changed.emit()
		return {"ok": true}
	var recovered := false
	if exact or _computer_frontier_matches(bool(_computer_hold_frontier.paused)):
		var rolled_back: Dictionary = _set_presentation_paused(bool(_computer_hold_frontier.paused))
		recovered = rolled_back.get("ok", false) and _computer_frontier_matches(bool(_computer_hold_frontier.paused))
	_computer_hold_changing = false
	if recovered:
		_clear_computer_hold()
		return _command_failure(&"computer_suspend_failed")
	computer_hold_changed.emit()
	return {"ok": false, "code": &"computer_suspend_unproven", "recovery_required": true}

func release_computer_captions(host: Node) -> Dictionary:
	if _computer_hold_frontier.is_empty(): return {"ok": true}
	if _computer_hold_changing or not _pause_handle.is_empty() or _pause_changing or is_pause_restore_pending():
		return _command_failure(&"narrative_suspended")
	if _mutation_gate == null: return _command_failure(&"computer_source_unavailable")
	var guarded: Dictionary = _mutation_gate.guard_external(&"scene_computer")
	if not guarded.get("ok", false): return guarded
	if _computer_hold_host.get_ref() != host or not _computer_frontier_matches(true):
		return _command_failure(&"computer_source_changed")
	_computer_hold_changing = true
	var prior_paused := bool(_computer_hold_frontier.paused)
	var released: Dictionary = _set_presentation_paused(prior_paused)
	var exact := _computer_frontier_matches(prior_paused)
	_computer_hold_changing = false
	if not released.get("ok", false) or not exact:
		if exact or _computer_frontier_matches(true):
			_computer_hold_changing = true
			_set_presentation_paused(true)
			_computer_hold_changing = false
		return {"ok": false, "code": &"computer_resume_unproven", "recovery_required": true}
	_clear_computer_hold()
	computer_hold_changed.emit()
	return {"ok": true}
