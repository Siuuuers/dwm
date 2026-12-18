extends "res://autoload/DialogicBridge.gd"

const SAVED_OPERATION := preload("res://tests/support/retained/ReadingOperationFixture.gd")
const CALENDAR_SESSION := preload("res://tests/support/retained/CalendarReadingSession.gd")
const HOSPITAL_CONTEXT := preload("res://tests/support/retained/HospitalFrozenContext.gd")
## Exercises retained calendar reading programmes with the native presentation owner.

var _reading_catalogues: Dictionary = {}

signal next_traversal_changed
signal _next_runtime_settled
var _next_runtime_result: Dictionary = {}
var _next_generation := 0

func _ensure_runtime_adapter(dialogic: Node) -> Dictionary:
	if _runtime_adapter != null: return {"ok": true}
	var adapter := preload("res://tests/support/retained/LegacyReadingRuntimeAdapter.gd").new()
	var bound := adapter.bind_runtime(dialogic)
	if bound.ok: _connect_runtime_adapter(adapter)
	return bound

func configure_catalogue(document: Dictionary) -> Dictionary:
	var session := CALENDAR_SESSION.new()
	var admitted := session.configure(document)
	if admitted.ok: _reading_catalogues[session.family] = session
	return admitted

func _can_prepare_next() -> bool:
	if not _has_exact_caption_source() or _mutation_gate == null \
			or _reading_session.family != "solo" \
			or _runtime_adapter == null \
			or _narrative_checkpoint_port == null \
			or not _narrative_checkpoint_port.has_method("commit_reading_next") \
			or not _runtime_adapter.has_method("prepare_reading_seek") \
			or not _runtime_adapter.has_method("apply_reading_seek") \
			or not _runtime_adapter.has_signal("reading_seek_finished"):
		return false
	return _line_presentation_context().get("ok", false)


func is_next_traversal_active() -> bool:
	return _progression_phase == ProgressionPhase.NEXT_ACTIVE


func _perform_caption_next(expected_frontier: Dictionary) -> Dictionary:
	var current := _prepare_caption_departure(expected_frontier)
	if not current.ok: return current
	var source := _reading_checkpoint_view()
	if not source.ok: return source
	var revision: int = _skip_profile.get_profile_revision()
	var planned: Dictionary = _reading_session.prepare_next(current.value.caption_publication,
		Callable(_skip_profile, "is_caption_variant_witnessed"))
	if not planned.ok: return planned
	var plan: Dictionary = planned.value
	var target_reading := SAVED_OPERATION.project_view(plan, "destination")
	var source_reading := SAVED_OPERATION.project_view(plan, "source")
	if not target_reading.ok: return target_reading
	if not source_reading.ok: return source_reading
	if not _reading_catalogues.has("solo"): return _READING_SESSION._fail(&"reading_catalogue_invalid")
	var candidate: CALENDAR_SESSION = _reading_catalogues["solo"].fork_catalogue()
	var restored: Dictionary = candidate.restore(target_reading.value, plan.entry_id)
	if not restored.ok: return restored
	var destination_line := "" if plan.destination.kind == "completion" else str(plan.destination.caption.beat.line_id)
	var programme: Dictionary = _reading_session.entry_program(plan.entry_id)
	if not programme.ok: return programme
	var native: Dictionary = _runtime_adapter.prepare_reading_seek(current.value.caption_publication,
		str(_active_entry.get("label", programme.value.label)), programme.value.lines, destination_line)
	if not native.get("ok", false): return native
	var before: Dictionary = _line_presentation_context(expected_frontier)
	if not before.get("ok", false) or _skip_profile.get_profile_revision() != revision:
		return _command_failure(&"presentation_frontier_changed")
	var acquired: Dictionary = _mutation_gate.acquire(&"causal_transaction")
	if not acquired.get("ok", false): return acquired
	var lease: String = acquired.value.token
	_progression_phase = ProgressionPhase.NEXT_ACTIVE
	_next_generation += 1
	_next_runtime_result = {}
	next_traversal_changed.emit()
	var operation_id: String = source_reading.value.next_operation.operation_id
	var source_checkpoint: Dictionary = source.value.merged({"reading_session": source_reading.value}, true)
	var saved_source: Dictionary = _narrative_checkpoint_port.commit_reading_next(source_checkpoint, operation_id, "source")
	if not saved_source.get("ok", false): return _finish_next(lease, saved_source)
	if not _next_source_matches(expected_frontier, revision):
		return _finish_next(lease, _next_fatal(&"reading_next_source_replaced", false))
	_reading_session.next_operation = source_reading.value.next_operation.duplicate(true)
	var destination_checkpoint: Dictionary = source.value.merged({"reading_session": target_reading.value}, true)
	var saved_target: Dictionary = _narrative_checkpoint_port.commit_reading_next(destination_checkpoint, operation_id, "destination")
	if not saved_target.get("ok", false): return _finish_next(lease, saved_target)
	if not _next_source_matches(expected_frontier, revision):
		return _finish_next(lease, _next_fatal(&"reading_next_source_replaced"))
	var settled := Callable(self, "_on_next_runtime_finished").bind(_next_generation)
	_runtime_adapter.connect("reading_seek_finished", settled)
	_reading_session = candidate
	var applied: Dictionary = _runtime_adapter.apply_reading_seek(native.value, candidate.ledger, target_reading.value.frontier)
	if applied.get("ok", false) and applied.get("value", {}).get("pending", false) and _next_runtime_result.is_empty():
		await _next_runtime_settled
	if _runtime_adapter.is_connected("reading_seek_finished", settled):
		_runtime_adapter.disconnect("reading_seek_finished", settled)
	var result := applied
	if applied.get("ok", false) and not _next_runtime_result.is_empty(): result = _next_runtime_result
	if not result.get("ok", false):
		return _finish_next(lease, _next_fatal(StringName(result.get("code", "reading_next_projection_failed"))))
	return _finish_next(lease, {"ok": true, "code": &"next_complete", "value": {
		"destination": plan.destination.kind, "operation_id": operation_id}, "receipt": saved_target.get("receipt", {})})


func _next_source_matches(frontier: Dictionary, revision: int) -> bool:
	return _line_presentation_context(frontier, false).get("ok", false) \
		and _skip_profile.get_profile_revision() == revision


func _on_next_runtime_finished(result: Dictionary, generation: int) -> void:
	if _progression_phase != ProgressionPhase.NEXT_ACTIVE or generation != _next_generation or not _next_runtime_result.is_empty(): return
	_next_runtime_result = {"ok": result.get("ok", false), "code": result.get("code", "reading_next_projection_failed")}
	_next_runtime_settled.emit()


func _next_fatal(code: StringName, destination_durable: bool = true) -> Dictionary:
	_mutation_gate.latch_fatal({"source": "DialogicBridge", "phase": "reading_next",
		"code": str(code), "details": {"destination_durable": destination_durable}})
	return {"ok": false, "code": code, "fatal": true}


func _finish_next(lease: String, result: Dictionary) -> Dictionary:
	var returned := result.duplicate()
	if _mutation_gate.is_fatal_latched():
		returned["fatal"] = true
	else:
		var released: Dictionary = _mutation_gate.release(&"causal_transaction", lease)
		if not released.get("ok", false): returned = _next_fatal(&"reading_next_lease_lost")
	_progression_phase = ProgressionPhase.NEXT_ADMITTING
	next_traversal_changed.emit()
	reading_session_changed.emit()
	return returned


func capture_next_physical_checkpoint() -> Dictionary:
	if not has_reading_session() or _reading_session.next_operation.is_empty():
		return {"ok": true, "value": {}}
	if _reading_session.boundary != "between_entries":
		return _command_failure(&"reading_next_physical_boundary_invalid")
	return capture_reading_checkpoint(false)


func begin_hospital_reading(command: Dictionary) -> Dictionary:
	var entry_id := _reading_command_entry(command)
	if not _reading_catalogues.has("hospital"):
		return {"ok": true, "value": {"enabled": false}}
	var candidate: CALENDAR_SESSION = _reading_catalogues["hospital"].fork_catalogue()
	if not candidate.catalogue.has(entry_id): return {"ok": true, "value": {"enabled": false}}
	if has_active_playback() and not is_hospital_reading_restore_for(command):
		return _command_failure(&"narrative_playback_active")
	var request := command.duplicate()
	request.erase("physical_token")
	request.erase("command_sha256")
	var frozen := preload("res://tests/support/retained/HospitalFrozenContext.gd").validate_request(request)
	if not frozen.ok: return frozen
	var hashed := preload("res://tests/support/retained/ScheduleStateSchema.gd").canonical_sha256(request)
	if not hashed.get("ok", false) or command.get("command_sha256") != hashed.value.sha256 \
			or command.get("physical_token") != HOSPITAL_CONTEXT.derive_token(
				str(command.completion_transaction_id), str(command.command_sha256)):
		return _command_failure(&"reading_context_invalid")
	var owned_command := command.duplicate(true)
	var context := {"expected_stage": "hospital", "role": "hospital",
		"transaction_id": str(command.completion_transaction_id) + ":hospital",
		"playback_id": str(command.physical_token) + ":hospital",
		"presentation": owned_command.context.presentation}
	var begun: Dictionary = candidate.begin(str(command.completion_transaction_id), entry_id)
	if not begun.ok: return begun
	var admitted: Dictionary = candidate.admit(entry_id, context)
	if not admitted.ok: return admitted
	var reading := begin_reading_session(command)
	if not reading.get("ok", false) or not reading.get("value", {}).get("enabled", false): return reading
	_hospital_reading_command = owned_command
	_hospital_reading_token = ""
	_hospital_reading_completed = false
	if reading.value.get("restoring", false): return reading
	if reading.value.get("restored", false):
		_hospital_reading_token = str(reading.value.receipt.get("playback_token", ""))
		reading_session_changed.emit()
		return reading
	var started := start_entry(entry_id, context)
	if not started.get("ok", false):
		_hospital_reading_command = {}
		_hospital_reading_token = ""
		retire_reading_session()
		return started
	return {"ok": true, "value": {"enabled": true}, "receipt": started.receipt}


func can_capture_hospital_reading_checkpoint(command: Dictionary) -> bool:
	return not _hospital_reading_command.is_empty() and command == _hospital_reading_command \
		and has_reading_session() and _reading_session.family == "hospital" \
		and _reading_session.command_id == command.get("completion_transaction_id") \
		and _reading_session.latest_entry == _reading_command_entry(command) \
		and _active_entry.get("token", "") == _hospital_reading_token \
		and not _hospital_reading_token.is_empty() and can_capture_reading_checkpoint()


func begin_reading_session(command: Dictionary) -> Dictionary:
	var entry_id := _reading_command_entry(command)
	var catalogue := _reading_catalogue_for_entry(entry_id)
	if catalogue == null: return {"ok": true, "value": {"enabled": false}}
	var candidate: CALENDAR_SESSION = catalogue.fork_catalogue()
	if not candidate.catalogue.has(entry_id) or command.get("context", {}).get("kind") != candidate.family:
		if not _reading_restore_pending.is_empty() or _reading_restore_adoption:
			return _command_failure(&"reading_restore_command_mismatch")
		retire_reading_session()
		return {"ok": true, "value": {"enabled": false}}
	if _reading_restore_adoption:
		if _reading_session == null or _reading_session.pre_entry_id != entry_id \
				or _reading_session.command_id != command.get("completion_transaction_id") \
				or not _reading_command_matches(command, _reading_adoption_checkpoint):
			return _command_failure(&"reading_restore_command_mismatch")
		_reading_restore_adoption = false
		var receipt := {}
		if not _active_entry.is_empty():
			receipt = {"entry_id": _active_entry.entry_id, "playback_token": _active_entry.token,
				"context_fingerprint": _active_entry.context_fingerprint}
		return {"ok": true, "value": {"enabled": true, "restored": true,
			"checkpoint": _reading_adoption_checkpoint.duplicate(true), "receipt": receipt}}
	if not _reading_restore_pending.is_empty():
		if not _reading_command_matches(command, _reading_restore_pending):
			return _command_failure(&"reading_restore_command_mismatch")
		return {"ok": true, "value": {"enabled": true, "restoring": true}}
	var begun: Dictionary = candidate.begin(str(command.get("completion_transaction_id", "")), entry_id)
	if not begun.ok: return begun
	_hospital_reading_command = {}
	_hospital_reading_token = ""
	_hospital_reading_completed = false
	_reading_session = candidate
	reading_session_changed.emit()
	return {"ok": true, "value": {"enabled": true}}


func retire_completed_hospital_reading(command: Dictionary) -> Dictionary:
	if _hospital_reading_command.is_empty():
		if not has_reading_session() or _reading_session.family != "hospital":
			return {"ok": true, "value": {"retired": false}}
		if _reading_restore_adoption and _hospital_reading_completed \
				and _reading_session.boundary == "between_entries" and not has_active_playback() \
				and (command.is_empty() or _reading_command_matches(command, _reading_adoption_checkpoint)):
			retire_reading_session()
			return {"ok": true, "value": {"retired": true}}
		return _command_failure(&"hospital_reading_retirement_unavailable")
	if command.is_empty() or command != _hospital_reading_command or not _hospital_reading_completed \
			or not has_reading_session() or _reading_session.family != "hospital" \
			or _reading_session.command_id != command.get("completion_transaction_id") \
			or _reading_session.boundary != "between_entries" or has_active_playback():
		return _command_failure(&"hospital_reading_retirement_unavailable")
	retire_reading_session()
	return {"ok": true}


func is_hospital_reading_restore_for(command: Dictionary) -> bool:
	var checkpoint := _reading_restore_pending if not _reading_restore_pending.is_empty() else _reading_adoption_checkpoint
	if _reading_restore_pending.is_empty() and not _reading_restore_adoption: return false
	if not _pause_handle.is_empty(): return false
	if not _reading_restore_pending.is_empty():
		if has_active_playback(): return false
	elif _reading_restore_token.is_empty() or _active_entry.get("token", "") != _reading_restore_token:
		return false
	var reading: Dictionary = checkpoint.get("reading_session", {})
	return reading.get("schema_version") == 3 and reading.get("family") == "hospital" \
		and reading.get("boundary") == "line" and _reading_command_matches(command, checkpoint)


func _line_witness_stage_allowed() -> bool:
	if _has_exact_caption_source() and _reading_session.family == "hospital":
		return _active_entry.get("stage") == "hospital" and can_capture_hospital_reading_checkpoint(_hospital_reading_command)
	return super._line_witness_stage_allowed() if _has_exact_caption_source() else _active_entry.get("stage", "") in _line_witness_stages


func require_dialogic() -> Dictionary:
	if is_dialogic_available():
		return {"ok": true}
	return {"ok": false, "reason": "dialogic_missing", "message": MISSING_DIALOGIC_MESSAGE}


func start_timeline_id(timeline_id: String, context: Dictionary = {}) -> Dictionary:
	if not _pause_handle.is_empty():
		return {"ok": false, "reason": "narrative_suspended", "timeline_id": timeline_id}
	if not _active_entry.is_empty():
		var fail0 := {"ok": false, "reason": "semantic_entry_active", "timeline_id": timeline_id,
			"message": "a semantic entry playback is active; abort or complete it first"}
		emit_signal("timeline_failed", fail0)
		return fail0
	if has_active_playback():
		var busy := {"ok": false, "reason": "narrative_playback_active", "timeline_id": timeline_id}
		timeline_failed.emit(busy)
		return busy
	var req := require_dialogic()
	if not req["ok"]:
		var fail := {"ok": false, "reason": "dialogic_missing", "timeline_id": timeline_id, "message": MISSING_DIALOGIC_MESSAGE}
		emit_signal("timeline_failed", fail)
		return fail
	if timeline_id == "hospital.faint" and context.has("presentation"):
		var frozen := HOSPITAL_CONTEXT.validate(context)
		if not frozen.get("ok", false): return frozen
		var semantic_id: String = str(context.presentation.fields.entry_id)
		var located := _resolve_entry_for_playback(semantic_id, -1)
		if not located.get("ok", false): return located
		return _start_at_path(timeline_id, str(located.value.path), context, str(located.value.label))
	var located: Dictionary = _catalog.get_path_for_id(timeline_id)
	if not located.get("ok", false):
		var fail2 := {"ok": false, "reason": "unknown_timeline_id", "timeline_id": timeline_id}
		emit_signal("timeline_failed", fail2)
		return fail2
	var path := str((located.get("value", {}) as Dictionary).get("path", ""))
	if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
		var fail3 := {"ok": false, "reason": "timeline_file_missing", "timeline_id": timeline_id, "path": path}
		emit_signal("timeline_failed", fail3)
		return fail3
	return _start_at_path(timeline_id, path, context)


func start_timeline_path(path: String, context: Dictionary = {}) -> Dictionary:
	var fail := {"ok": false, "reason": "start_timeline_path_retired", "path": path,
		"message": "production path starts are retired; start_entry is the semantic surface"}
	emit_signal("timeline_failed", fail)
	return fail


func _start_at_path(timeline_id: String, path: String, context: Dictionary, label: String = "") -> Dictionary:
	var dialogic := get_node_or_null("/root/Dialogic")
	if dialogic == null or not dialogic.has_method("start"):
		var fail := {"ok": false, "reason": "dialogic_missing", "path": path, "message": MISSING_DIALOGIC_MESSAGE}
		emit_signal("timeline_failed", fail)
		return fail
	var caption_styles: Object = null
	var witnessed_hospital := timeline_id == "hospital.faint"
	if witnessed_hospital:
		if dialogic.has_method("get_subsystem"):
			caption_styles = dialogic.get_subsystem("Styles")
		if caption_styles == null or not caption_styles.has_method("load_style"):
			var fail := {"ok": false, "reason": "dialogic_style_unavailable", "timeline_id": timeline_id}
			emit_signal("timeline_failed", fail)
			return fail
	var bound := _ensure_runtime_adapter(dialogic)
	if not bound.get("ok", false):
		timeline_failed.emit(bound)
		return bound
	if _runtime_adapter.has_method("is_bound_to_runtime") and not _runtime_adapter.is_bound_to_runtime(dialogic):
		return {"ok": false, "reason": "dialogic_runtime_mismatch", "timeline_id": timeline_id}
	if has_active_playback():
		return {"ok": false, "reason": "narrative_playback_active", "timeline_id": timeline_id}
	if witnessed_hospital and context.has("presentation"):
		var frozen := HOSPITAL_CONTEXT.validate(context)
		if not frozen.get("ok", false): return frozen
		var installed: Dictionary = _runtime_adapter.install_frozen_presentation(context.presentation)
		if not installed.get("ok", false): return installed
	var before := {"id": _current_timeline_id, "context": _current_timeline_context}
	_ordinary_speech_counter += 1
	_start_in_progress = true
	_current_timeline_id = timeline_id
	_current_timeline_context = context.duplicate(true)
	READ_ONLY.freeze(_current_timeline_context)
	_ordinary_playback = {"timeline_id": timeline_id, "context": _current_timeline_context, "cache_before": before,
		"speech_token": "ordinary-%d" % _ordinary_speech_counter, "content_locale": "en",
		"suppress_first_speech": false}
	scene_art_changed.emit()
	preference_boundary_step.emit(&"clear")
	var started: Dictionary = _start_with_scene_art(path, label)
	_start_in_progress = false
	if not started.get("ok", false):
		if witnessed_hospital and context.has("presentation"): _runtime_adapter.release_frozen_presentation()
		_ordinary_playback = {}
		scene_art_changed.emit()
		_current_timeline_id = before.id
		_current_timeline_context = before.context
		var failed := {"ok": false, "reason": "runtime_start_failed", "timeline_id": timeline_id, "cause": started}
		timeline_failed.emit(failed)
		return failed
	emit_signal("timeline_started", timeline_id, path)
	return {"ok": true, "timeline_id": timeline_id, "path": path}


func _start_with_scene_art(path: String, label_or_index: Variant) -> Dictionary:
	_prepare_scene_art()
	return _runtime_adapter.start_timeline(path, label_or_index)


func apply_restore_silent(plan: Dictionary) -> Dictionary:
	if typeof(plan.get("route_ready_token")) != TYPE_DICTIONARY:
		return {"ok": false, "code": &"missing_route_ready_token", "message": "narrative apply requires the route-ready token"}
	if has_active_playback():
		return _playback_failure(&"narrative_playback_active", "restore cannot replace standing playback")
	if has_reading_session(): retire_reading_session()
	_reading_restore_pending = {}
	var checkpoint: Dictionary = plan.get("narrative_checkpoint", {}) if typeof(plan.get("narrative_checkpoint")) == TYPE_DICTIONARY else {}
	checkpoint = checkpoint.duplicate(true)
	READ_ONLY.freeze(checkpoint)
	var position := str(plan.get("position", ""))
	if _runtime_adapter != null and position != "":
		var path := str(plan.get("timeline_path", ""))
		var index := int(plan.get("resume_event_index", 0)) if plan.get("resume_event_index") != null else 0
		match position:
			"revealed_event", "before_event":
				var captured: Dictionary = _runtime_adapter.capture_restore_state()
				if not captured.get("ok", false): return captured
				var before := {"id": _current_timeline_id, "context": _current_timeline_context}
				_ordinary_speech_counter += 1
				_current_timeline_id = str(checkpoint.get("timeline_id", ""))
				_current_timeline_context = checkpoint
				_ordinary_playback = {"timeline_id": _current_timeline_id,
					"context": _current_timeline_context, "cache_before": before,
					"runtime_before": captured.get("value", {}).get("backup", {}),
					"speech_token": "ordinary-%d" % _ordinary_speech_counter, "content_locale": "en",
					"suppress_first_speech": true}
				_restore_playback_started = true
				if position == "before_event": _runtime_adapter.set_paused(true)
				_start_in_progress = true
				_prepare_scene_art()
				var started: Dictionary = _runtime_adapter.start_timeline(path, index)
				_start_in_progress = false
				if not started.get("ok", false):
					_on_playback_start_failed(started)
					return started
				if position == "before_event":
					_resume_counter += 1
					_pending_resume_token = "resume-%d" % _resume_counter
				else:
					_runtime_adapter.reveal_current_line()
				return {"ok": true, "code": &"ok"}
			"external_route", "timeline_complete":
				pass
			_:
				return {"ok": false, "code": &"invalid_restore_position", "message": position}
	_current_timeline_id = str(checkpoint.get("timeline_id", ""))
	_current_timeline_context = checkpoint
	return {"ok": true, "code": &"ok"}


func finalize_restore() -> Dictionary:
	_restore_playback_started = false
	if _pending_resume_token != "":
		call_deferred("_resume_pending_restore", _pending_resume_token)
	return {"ok": true, "code": &"ok"}


func _resume_pending_restore(token: String) -> void:
	if token.is_empty() or token != _pending_resume_token:
		return
	_pending_resume_token = ""
	if _runtime_adapter != null and _runtime_adapter.has_method("set_paused"):
		_runtime_adapter.set_paused(false)


func stage_reading_restore(checkpoint: Dictionary) -> Dictionary:
	var checked := validate_reading_checkpoint(checkpoint)
	if not checked.ok: return checked
	_reading_restore_pending = checkpoint.duplicate(true)
	_reading_restore_token = ""
	return {"ok": true}


func _resume_reading_checkpoint(checkpoint: Dictionary, execution_mode: StringName) -> Dictionary:
	if checkpoint.get("reading_session") is Dictionary and typeof(checkpoint.reading_session.get("schema_version")) == TYPE_INT and checkpoint.reading_session.schema_version in [5, 6, 7]:
		return _command_failure(&"scene_restore_owner_unavailable")
	if execution_mode != &"canonical": return _command_failure(&"rehearsal_commit_denied")
	var checked := _prepare_reading_checkpoint(checkpoint)
	if not checked.ok: return checked
	if has_active_playback(): return _command_failure(&"narrative_playback_active")
	var candidate: CALENDAR_SESSION = checked.value.candidate
	if candidate.family == "hospital" and not _hospital_reading_command.is_empty() \
			and not _reading_command_matches(_hospital_reading_command, checkpoint):
		return _command_failure(&"reading_restore_command_mismatch")
	_reading_session = candidate
	_reading_restore_pending = {}
	_reading_restore_adoption = candidate.family != "hospital" or _hospital_reading_command.is_empty()
	_reading_adoption_checkpoint = checkpoint.duplicate(true)
	if checkpoint.reading_session.boundary == "between_entries":
		if candidate.family == "hospital": _hospital_reading_completed = true
		reading_session_changed.emit()
		return {"ok": true, "value": {}, "receipt": {}}
	_reading_resume_frontier = _reading_adoption_checkpoint.reading_session.frontier
	if candidate.boundary == "notification":
		_reading_resume_frontier = {"line_id": candidate.marker_frontier.anchor.line_id,
			"publication_id": candidate.marker_frontier.anchor.publication_id}
	var started := _begin_entry_playback(checkpoint.entry_id, checkpoint.frozen_context,
		execution_mode, "resume", checkpoint.content_version)
	if started.get("ok", false): _reading_restore_token = str(started.get("receipt", {}).get("playback_token", ""))
	_reading_resume_frontier = {}
	return started


func start_entry(entry_id: String, context: Dictionary, execution_mode: StringName = &"canonical") -> Dictionary:
	if not _initialized:
		return _playback_failure(&"not_initialized", "initialize the bridge first")
	if not (execution_mode in _EXECUTION_MODES):
		return _playback_failure(&"invalid_execution_mode",
			"%s is not a declared execution mode (canonical or rehearsal)" % String(execution_mode))
	if not _exact_context_keys(context):
		return _playback_failure(&"invalid_playback_context",
			"start_entry context keys must be exactly " + str(_PLAYBACK_CONTEXT_KEYS))
	var presentation := _validate_frozen_projection(entry_id, context)
	if not presentation.ok: return presentation
	return _begin_entry_playback(entry_id, context, execution_mode, "playback")


func resume_entry(checkpoint: Dictionary, execution_mode: StringName = &"canonical") -> Dictionary:
	if checkpoint.has("reading_session"):
		return _resume_reading_checkpoint(checkpoint, execution_mode)
	var checked := _check_resume_checkpoint(checkpoint, execution_mode)
	if not checked.get("ok", false):
		return checked
	return _begin_entry_playback(str(checkpoint["entry_id"]),
		(checked["value"] as Dictionary)["frozen"], execution_mode,
		"resume", int(checkpoint["content_version"]))


func validate_resume_checkpoint(checkpoint: Dictionary,
		execution_mode: StringName = &"canonical") -> Dictionary:
	var checked := _check_resume_checkpoint(checkpoint, execution_mode)
	if not checked.get("ok", false):
		return checked
	var resolved := _resolve_entry_for_playback(str(checkpoint["entry_id"]),
		int(checkpoint["content_version"]))
	if not resolved.get("ok", false):
		return resolved
	var fingerprinted := _context_fingerprint((checked["value"] as Dictionary)["frozen"])
	if not fingerprinted.get("ok", false):
		return fingerprinted
	return {"ok": true, "code": &"validated", "value": {
		"content_version": int((resolved["value"] as Dictionary)["content_version"]),
		"context_fingerprint": str(fingerprinted.value),
		"entry_id": str(checkpoint["entry_id"]),
		"stage": str(checkpoint["stage"]),
		"transaction_id": str(checkpoint["transaction_id"]),
	}, "receipt": {}}


func _check_resume_checkpoint(checkpoint: Dictionary, execution_mode: StringName) -> Dictionary:
	if not _initialized:
		return _playback_failure(&"not_initialized", "initialize the bridge first")
	if not (execution_mode in _EXECUTION_MODES):
		return _playback_failure(&"invalid_execution_mode",
			"%s is not a declared execution mode (canonical or rehearsal)" % String(execution_mode))
	if not _exact_keys(checkpoint, _RESUME_CHECKPOINT_KEYS):
		return _playback_failure(&"invalid_resume_checkpoint",
			"resume checkpoint keys must be exactly " + str(_RESUME_CHECKPOINT_KEYS))
	var frozen: Variant = checkpoint["frozen_context"]
	if typeof(frozen) != TYPE_DICTIONARY or not _exact_context_keys(frozen as Dictionary):
		return _playback_failure(&"invalid_playback_context",
			"resume frozen_context keys must be exactly " + str(_PLAYBACK_CONTEXT_KEYS))
	var presentation := _validate_frozen_projection(str(checkpoint["entry_id"]), frozen)
	if not presentation.ok: return presentation
	if str(checkpoint["stage"]) != str((frozen as Dictionary)["expected_stage"]):
		return _playback_failure(&"resume_stage_mismatch",
			"checkpoint stage %s != frozen expected_stage %s"
			% [str(checkpoint["stage"]), str((frozen as Dictionary)["expected_stage"])])
	if str(checkpoint["transaction_id"]) != str((frozen as Dictionary)["transaction_id"]):
		return _playback_failure(&"resume_transaction_mismatch",
			"checkpoint transaction %s != frozen transaction %s"
			% [str(checkpoint["transaction_id"]), str((frozen as Dictionary)["transaction_id"])])
	return {"ok": true, "value": {"frozen": frozen as Dictionary}}


func _resolve_entry_for_playback(entry_id: String, expected_version: int) -> Dictionary:
	var resolved: Variant = _catalog.get_entry(entry_id, _current_locale())
	if typeof(resolved) != TYPE_DICTIONARY:
		return _playback_failure(&"entry_resolution_failed", entry_id)
	if not (resolved as Dictionary).get("ok", false):
		return resolved
	var locator: Dictionary = (resolved as Dictionary)["value"]
	var path := str(locator.get("path", ""))
	if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
		return _playback_failure(&"entry_master_missing", path)
	var record := _entry_record(entry_id)
	if record.is_empty():
		return _playback_failure(&"entry_record_missing",
			"%s resolves through the catalog but has no record in the shipped entry document" % entry_id)
	var content_version := int(record.get("content_version", 0))
	if expected_version >= 0 and content_version != expected_version:
		return _playback_failure(&"entry_content_version_mismatch",
			"checkpoint content_version %d != record content_version %d"
			% [expected_version, content_version])
	return {"ok": true, "value": {
		"content_version": content_version,
		"content_locale": str(locator.get("locale", "")),
		"label": str(locator.get("label", "")),
		"path": path,
		"used_fallback": bool(locator.get("used_fallback", false)),
	}}


func _context_fingerprint(context: Dictionary) -> Dictionary:
	var emitted: Dictionary = _CANONICAL_JSON.stringify(context)
	if not emitted.get("ok", false):
		return _playback_failure(&"context_not_canonical", str(emitted.get("message", "")))
	return {"ok": true, "value": str(emitted.value).sha256_text()}


func _begin_entry_playback(entry_id: String, context: Dictionary, execution_mode: StringName,
		token_kind: String, expected_version: int = -1) -> Dictionary:
	var presentation := _validate_frozen_projection(entry_id, context)
	if not presentation.ok: return presentation
	if not _pause_handle.is_empty(): return _playback_failure(&"narrative_suspended", "Pause retains playback custody")
	if has_active_playback():
		var standing := str(_active_entry.get("token", ""))
		return _playback_failure(&"entry_already_active", "%s is still active" % standing)
	var resolved := _resolve_entry_for_playback(entry_id, expected_version)
	if not resolved.get("ok", false):
		return resolved
	var locator: Dictionary = resolved["value"]
	var path := str(locator["path"])
	var label := str(locator["label"])
	var content_version := int(locator["content_version"])
	var fingerprinted := _context_fingerprint(context)
	if not fingerprinted.get("ok", false):
		return fingerprinted
	var frozen := context.duplicate(true)
	var fingerprint := str(fingerprinted.value)
	var reading: bool = execution_mode == &"canonical" and has_reading_session() \
		and (token_kind != "resume" or not _reading_resume_frontier.is_empty()) \
		and _reading_session.catalogue.has(entry_id)
	if reading:
		var compatible := _validate_reading_entry(_reading_session, entry_id, frozen)
		if not compatible.ok: return compatible
		if _reading_session.catalogue_schema_version == 2: label = compatible.label
		var retained_boundary: String = _reading_session.boundary
		var frame: Dictionary = _reading_session.admit(entry_id, frozen)
		if not frame.ok: return frame
		if token_kind == "resume" and retained_boundary == "notification": _reading_session.boundary = retained_boundary
		var bound: Dictionary = _runtime_adapter.bind_caption_ledger(_reading_session.ledger,
			_reading_session.command_id, entry_id)
		if not bound.ok: return bound
		if _reading_session.marker_entries.has(entry_id):
			var marker_bound: Dictionary = _runtime_adapter.bind_reading_marker(_reading_session.marker_entries[entry_id],
				_reading_session.marker_frontier if _reading_session.boundary == "notification" else {})
			if not marker_bound.ok: return marker_bound
	elif has_reading_session():
		retire_reading_session()
	var has_frozen_variables := false
	if frozen.has("presentation"):
		if _runtime_adapter == null or not _runtime_adapter.has_method("install_frozen_presentation"):
			return _playback_failure(&"frozen_context_runtime_unavailable", entry_id)
		var installed: Dictionary = _runtime_adapter.install_frozen_presentation(frozen.presentation)
		if not installed.get("ok", false): return installed
		has_frozen_variables = true
	var token := ""
	if token_kind == "resume":
		_resume_counter += 1
		token = "resume-%d" % _resume_counter
	else:
		_playback_counter += 1
		token = "playback-%d" % _playback_counter
	_active_entry = {
		"token": token,
		"entry_id": entry_id,
		"stage": str(frozen["expected_stage"]),
		"transaction_id": str(frozen["transaction_id"]),
		"context_fingerprint": fingerprint,
		"execution_mode": execution_mode,
		"content_version": content_version,
		"path": path,
		"label": label,
		"used_fallback": bool(locator.get("used_fallback", false)),
		"content_locale": str(locator.get("content_locale", "")),
		"suppress_first_speech": token_kind == "resume",
		"frozen_context": frozen,
	}
	if not _hospital_reading_command.is_empty() and entry_id == _reading_command_entry(_hospital_reading_command) \
			and frozen.playback_id == str(_hospital_reading_command.physical_token) + ":hospital" \
			and frozen.transaction_id == str(_hospital_reading_command.completion_transaction_id) + ":hospital":
		_hospital_reading_token = token
	_start_in_progress = true
	var started := _start_semantic_playback(path, label)
	_start_in_progress = false
	if not started.get("ok", false):
		if str(_active_entry.get("token", "")) == token:
			if has_frozen_variables: _runtime_adapter.release_frozen_presentation()
			_active_entry = {}
			scene_art_changed.emit()
		return started
	return {"ok": true, "code": &"started", "value": {}, "receipt": {
		"entry_id": entry_id,
		"playback_token": token,
		"content_version": content_version,
		"context_fingerprint": fingerprint,
		"path": path,
		"label": label,
		"used_fallback": bool(locator.get("used_fallback", false)),
	}}


func _start_semantic_playback(path: String, label: String) -> Dictionary:
	if _runtime_adapter == null:
		var dialogic := get_node_or_null("/root/Dialogic")
		if not require_dialogic().ok or dialogic == null or not dialogic.has_method("start"):
			return _playback_failure(&"dialogic_missing", MISSING_DIALOGIC_MESSAGE)
		var bound := _ensure_runtime_adapter(dialogic)
		if not bound.get("ok", false): return bound
	preference_boundary_step.emit(&"clear")
	if not _reading_resume_frontier.is_empty():
		_prepare_scene_art()
		return _runtime_adapter.start_reading_frontier(path, _reading_resume_frontier, label)
	var result := _start_with_scene_art(path, label)
	if not result.get("ok", false): return _playback_failure(&"runtime_start_failed", label)
	return {"ok": true}


func _exact_context_keys(context: Dictionary) -> bool:
	if context.size() != _PLAYBACK_CONTEXT_KEYS.size() + (1 if context.has("presentation") else 0):
		return false
	for key in _PLAYBACK_CONTEXT_KEYS:
		if not context.has(key):
			return false
	return true


func _validate_frozen_projection(entry_id: String, context: Dictionary) -> Dictionary:
	if not context.has("presentation"): return {"ok": true}
	for key: String in _PLAYBACK_CONTEXT_KEYS:
		if not context.get(key) is String or str(context[key]).strip_edges().is_empty():
			return _playback_failure(&"invalid_playback_context", key)
	var checked := preload("res://scripts/narrative/FrozenPresentationContext.gd").validated_view(entry_id, context.presentation)
	if not checked.ok: return checked
	var fields: Dictionary = checked.value.fields
	if str(fields.entry_role) in ["solo_pre_challenge", "solo_post_challenge", "pair_pre_challenge_scene", "pair_post_challenge_scene"] \
			and (context.role != "dating_phase" or context.expected_stage != fields.phase):
		return _playback_failure(&"frozen_context_stage_mismatch", entry_id)
	return checked


func _prepare_reading_checkpoint(checkpoint: Dictionary, entry_contexts: Dictionary = {}) -> Dictionary:
	var expanded := _READING_SESSION.expanded_checkpoint_view(checkpoint)
	if not expanded.ok: return expanded
	checkpoint = expanded.value
	if checkpoint.get("reading_session") is Dictionary and typeof(checkpoint.reading_session.get("schema_version")) == TYPE_INT and checkpoint.reading_session.schema_version == 5:
		return prepare_scene_reading_candidate(expanded, entry_contexts)
	var catalogue := _reading_catalogue_for_entry(str(checkpoint.get("entry_id", "")))
	if catalogue == null: return _command_failure(&"reading_catalogue_unavailable")
	if not _exact_keys(checkpoint, _READING_CHECKPOINT_KEYS) or not checkpoint.get("reading_session") is Dictionary \
			or not checkpoint.get("entry_id") is String or not checkpoint.get("frozen_context") is Dictionary \
			or typeof(checkpoint.get("content_version")) != TYPE_INT or checkpoint.content_version <= 0:
		return _command_failure(&"reading_checkpoint_invalid")
	var base := checkpoint.duplicate()
	base.erase("manifest_fingerprint")
	base.erase("reading_session")
	var semantic := validate_resume_checkpoint(base)
	if not semantic.ok: return semantic
	var document := _ensure_entry_document()
	if not document.ok: return document
	if checkpoint.manifest_fingerprint != _ENTRY_MANIFEST.fingerprint(document.value):
		return _command_failure(&"reading_catalogue_mismatch")
	var candidate: CALENDAR_SESSION = catalogue.fork_catalogue()
	var reconstructed: Dictionary = candidate.restore(checkpoint.reading_session, checkpoint.entry_id)
	if not reconstructed.ok: return reconstructed
	var frames: Dictionary = checkpoint.reading_session.ledger.entry_contexts
	if frames.get(checkpoint.entry_id) != checkpoint.frozen_context \
			or (not entry_contexts.is_empty() and frames != entry_contexts):
		return _command_failure(&"reading_context_invalid")
	if candidate.catalogue[checkpoint.entry_id].content_version != checkpoint.content_version:
		return _command_failure(&"reading_catalogue_mismatch")
	for entry_id: String in frames:
		var context: Dictionary = frames[entry_id]
		if not _exact_context_keys(context): return _command_failure(&"reading_context_invalid")
		var validated := _validate_reading_entry(candidate, entry_id)
		if not validated.ok: return validated
	return {"ok": true, "value": {"candidate": candidate}}


func validate_reading_checkpoint(checkpoint: Dictionary, entry_contexts: Dictionary = {}) -> Dictionary:
	var prepared := _prepare_reading_checkpoint(checkpoint, entry_contexts)
	return {"ok": true} if prepared.ok else prepared


func _validate_reading_entry(session: RefCounted, entry_id: String, context: Dictionary = {}) -> Dictionary:
	if _runtime_adapter == null or not _runtime_adapter.has_method("validate_reading_entry"):
		return _command_failure(&"reading_catalogue_unavailable")
	var programme: Dictionary = session.entry_program(entry_id, context)
	if not programme.ok: return programme
	var row: Dictionary = programme.value
	var resolved := _resolve_entry_for_playback(entry_id, row.content_version)
	if not resolved.ok: return resolved
	var label: String = row.label if session.catalogue_schema_version == 2 else resolved.value.label
	var checked: Dictionary
	if session.marker_entries.has(entry_id):
		checked = _runtime_adapter.validate_reading_entry(resolved.value.path, label, row.lines, session.marker_entries[entry_id])
	else:
		checked = _runtime_adapter.validate_reading_entry(resolved.value.path, label, row.lines)
	return {"ok": true, "label": label} if checked.ok else checked


func stage_pause_restore(plan: Dictionary, semantic: bool, trusted_load: bool = false) -> Dictionary:
	return _stage_owned_pause_restore(plan.duplicate(true), semantic, trusted_load)


func finalize_pause_restore() -> Dictionary:
	if not is_pause_restore_pending() or not _pause_restore.staged or _pause_restore.cancelled:
		return _pause_failure(&"pause_restore_unavailable")
	_pause_restore.finalized = true
	return _pause_success({"deferred": true})


func complete_pause_restore(handle: Dictionary) -> Dictionary:
	if not handle.is_empty() and _scene_restore.get("pause_handle") == handle:
		return await super.complete_pause_restore(handle)
	if _pause_restore.get("handle") != handle or not _pause_restore.get("finalized", false) \
			or _mutation_gate == null or not _mutation_gate.is_internal_owner_active(&"restore"):
		return _pause_failure(&"pause_restore_unavailable")
	if _pause_restore.applied: return _pause_success({"restored": true})
	if not _pause_restore.cancelled:
		var retired := _retire_suspended_playback(handle)
		_pause_restore.cancelled = handle == _retired_pause_handle
		if not retired.get("ok", false): return retired
	elif not _pause_handle.is_empty():
		var released := _retire_suspended_playback(handle)
		if not released.get("ok", false): return released
	if _runtime_adapter.has_active_playback():
		await get_tree().process_frame
	if _runtime_adapter.has_active_playback(): return _pause_failure(&"pause_restore_runtime_busy")
	var applied: Dictionary = resume_entry(_pause_restore.plan) if _pause_restore.semantic \
		else apply_restore_silent(_pause_restore.plan)
	if not applied.get("ok", false): return applied
	if not _pause_restore.semantic:
		applied = finalize_restore()
		if not applied.get("ok", false): return applied
	_pause_restore.applied = true
	return _pause_success({"restored": true})


func capture_reading_checkpoint(complete_reveal: bool = false) -> Dictionary:
	if not has_reading_session() or _reading_session.family == "scene":
		return super.capture_reading_checkpoint(complete_reveal)
	var captured := _reading_checkpoint_view(complete_reveal)
	if captured.ok: captured.value = captured.value.duplicate(true)
	return captured


func _prepare_scene_art() -> void:
	var entry_id: String = get_current_scene_art().entry_id
	if entry_id == "hospital.faint" or entry_id.begins_with("hospital.faint."):
		scene_art_changed.emit()
		_prepare_witnessed_style()
	else:
		super._prepare_scene_art()

static var _skip_line_owners: Dictionary = {}
static var _line_witness_stages: Array = []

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
	return super.configure_skip_context(profile, mode)

func requires_line_presentation_acknowledgement() -> bool:
	return not _active_entry.is_empty() and not is_rehearsal_playback() \
		and _line_witness_stage_allowed() \
		and _runtime_adapter != null and (_has_exact_caption_source() \
			or _skip_line_owners.has(str(_runtime_adapter.current_line_id())))


func _mark_presentation_witnessed(identity: Dictionary) -> Dictionary:
	if identity.has("caption_variant"): return super._mark_presentation_witnessed(identity)
	return _skip_profile.mark_line_visited(identity.line_id)

func _is_presentation_witnessed(identity: Dictionary) -> bool:
	if identity.has("caption_variant"): return super._is_presentation_witnessed(identity)
	return _skip_profile.is_line_visited(identity.line_id)

func _capture_caption_identity(identity: Dictionary, publication: Dictionary = {}) -> Dictionary:
	if _has_exact_caption_source(): return super._capture_caption_identity(identity, publication)
	if not _skip_line_owners.has(identity.line_id): return _command_failure(&"unregistered_line_id")
	if _skip_line_owners[identity.line_id] != _active_entry.entry_id: return _command_failure(&"line_not_owned_by_current_entry")
	return {"ok": true, "value": identity}

func _reading_catalogue_for_entry(entry_id: String) -> CALENDAR_SESSION:
	return _reading_catalogues.get("hospital" if entry_id.begins_with("hospital.faint.day") else "solo")


func validate_scene_event_anchors(anchors: Array[Dictionary], checkpoint: Dictionary) -> Dictionary:
	if checkpoint.get("stage") == "scene" or checkpoint.get("reading_session", {}).get("schema_version") == 5:
		return super.validate_scene_event_anchors(anchors, checkpoint)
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
