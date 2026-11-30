extends "res://scripts/narrative/DialogicRuntimeAdapter.gd"

## Native semantic seeks used by retained calendar catalogues.

func validate_reading_line(path: String, entry_label: String, line_id: String, expected_text: String = "") -> Dictionary:
	var checked := _resolve_reading_line(path, entry_label, line_id, expected_text)
	return {"ok": true} if checked.ok else checked


func validate_reading_entry(path: String, entry_label: String, lines: Array, marker: Dictionary = {}) -> Dictionary:
	if path.is_empty() or entry_label.is_empty() or lines.is_empty() or not ResourceLoader.exists(path):
		return _fail(&"reading_entry_invalid", "an authored entry and ordered captions are required")
	var identifiers := {}
	for line: Variant in lines:
		if not line is Dictionary or not line.get("line_id") is String or line.line_id.is_empty() \
				or not line.get("text") is String or line.text.is_empty() or identifiers.has(line.line_id):
			return _fail(&"reading_entry_invalid", "the catalogue requires unique ordered captions")
		identifiers[line.line_id] = true
	var timeline := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as DialogicTimeline
	if timeline == null:
		return _fail(&"reading_entry_invalid", "the entry locator is not a timeline")
	timeline.process()
	var selected := false
	var labels := 0
	var ordinal := 0
	var ended := false
	var marker_count := 0
	for event: DialogicEvent in timeline.events:
		if event is DialogicLabelEvent:
			if str(event.name).begins_with("scene.marker."):
				if not selected:
					if not marker.is_empty() and event.name == marker.get("label"):
						return _fail(&"reading_marker_position_invalid", "the registered marker is outside its entry")
					continue
				if ended or marker.is_empty() or event.name != marker.get("label") or ordinal == 0 \
						or ordinal >= lines.size() or lines[ordinal - 1].line_id != marker.get("after_line_id") \
						or lines[ordinal].line_id != marker.get("before_line_id"):
					return _fail(&"reading_marker_position_invalid", "unregistered marker locator")
				marker_count += 1
				continue
			selected = event.name == entry_label
			if selected:
				labels += 1
				if labels > 1: return _fail(&"reading_entry_mismatch", "the entry label is ambiguous")
			continue
		if not selected or event is DialogicCommentEvent: continue
		if ended:
			return _fail(&"reading_entry_mismatch", "the entry contains events after its return")
		if event is DialogicReturnEvent:
			if ordinal != lines.size():
				return _fail(&"reading_entry_mismatch", "the entry returns before its registered captions")
			ended = true
			continue
		if not event is DialogicTextEvent or ordinal >= lines.size() \
				or _authored_line_id(event) != lines[ordinal].line_id or not _is_single_skip_line(event):
			return _fail(&"reading_entry_mismatch", "the native programme differs from its ordered catalogue")
		if not _reading_text_matches(event, lines[ordinal].text):
			return _fail(&"reading_line_content_mismatch", "the authored plain caption differs from its catalogue")
		ordinal += 1
	if labels != 1 or not ended or ordinal != lines.size() or marker_count != (0 if marker.is_empty() else 1):
		return _fail(&"reading_entry_mismatch", "the complete fixed entry must end with return")
	return {"ok": true}


func prepare_reading_seek(source_frontier: Dictionary, entry_label: String,
		ordered_lines: Array, destination_line_id: String = "") -> Dictionary:
	var source := capture_reading_frontier()
	if not source.ok or source.value != source_frontier or _dialogic.paused \
			or not _caption_seek_result.is_empty() or _dialogic.Inputs.auto_skip.enabled \
			or _dialogic.Inputs.auto_advance.is_enabled():
		return _fail(&"reading_seek_unavailable", "an exact current frontier with ordinary transport is required")
	var checked := validate_reading_entry(_requested_path, entry_label, ordered_lines)
	if not checked.ok: return checked
	var indices := _reading_seek_indices(entry_label, ordered_lines, destination_line_id)
	if not indices.ok: return indices
	var intent := {"source": source.value, "entry_id": _caption_entry,
		"destination_line_id": destination_line_id, "terminal": destination_line_id.is_empty()}
	if not _prepared_reading_seek.is_empty():
		intent["seek_id"] = _prepared_reading_seek.plan.seek_id
		if _prepared_reading_seek.plan == intent and _reading_seek_source_matches(_prepared_reading_seek) \
				and _prepared_reading_seek.lines == ordered_lines and _prepared_reading_seek.entry_label == entry_label:
			return {"ok": true, "value": intent}
	_reading_seek_serial += 1
	intent["seek_id"] = "reading-seek:%d:%d" % [get_instance_id(), _reading_seek_serial]
	var snapshot := _caption_ledger.snapshot()
	# The reading catalogue freezes its ordered lines and every nested row at registration.
	_prepared_reading_seek = {"plan": intent.merged({"source": source.value.duplicate()}, true), "lines": ordered_lines,
		"entry_label": entry_label, "indices": indices.value, "event": _caption_event,
		"ledger": _caption_ledger, "snapshot": snapshot,
		"request_id": _request_id, "generation": _runtime_generation}
	return {"ok": true, "value": intent}


func start_reading_frontier(path: String, frontier: Dictionary, entry_label: String = "") -> Dictionary:
	if not _bound or not _qualified_runtime or has_active_playback() or _caption_ledger == null:
		return _fail(&"reading_frontier_unavailable", "an idle bound caption session is required")
	var checked := _check_reading_occurrence(frontier)
	if not checked.ok: return checked
	var resolved := _resolve_reading_line(path, _caption_entry if entry_label.is_empty() else entry_label,
		frontier.line_id)
	if not resolved.ok: return resolved
	_caption_restore_frontier = frontier.duplicate()
	_caption_restore_queued = false
	var started := start_timeline(path, resolved.value)
	if not started.ok:
		_caption_restore_frontier = {}
		_caption_restore_queued = false
		return started
	return {"ok": true}


func _resolve_reading_line(path: String, entry_label: String, line_id: String, expected_text: String = "") -> Dictionary:
	if path.is_empty() or entry_label.is_empty() or line_id.is_empty() or not ResourceLoader.exists(path):
		return _fail(&"reading_line_unavailable", "an authored entry and line are required")
	var timeline := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as DialogicTimeline
	if timeline == null:
		return _fail(&"reading_line_unavailable", "the entry locator is not a timeline")
	timeline.process()
	var selected := false
	var labels := 0
	var found := -1
	for index: int in timeline.events.size():
		var event: DialogicEvent = timeline.events[index]
		if event is DialogicLabelEvent:
			if str(event.name).begins_with("scene.marker."): continue
			selected = event.name == entry_label
			if selected: labels += 1
		elif selected and event is DialogicTextEvent and _authored_line_id(event) == line_id:
			if found >= 0 or not _is_single_skip_line(event):
				return _fail(&"reading_line_ambiguous", "the authored line must name one single-beat event")
			if not expected_text.is_empty() and not _reading_text_matches(event, expected_text):
				return _fail(&"reading_line_content_mismatch", "the authored plain caption differs from its catalogue")
			found = index
	if labels != 1 or found < 0:
		return _fail(&"reading_line_unavailable", "the line is absent from its unique entry label")
	return {"ok": true, "value": found}


func prepare_marker_seek(entry_label: String, lines: Array, destination_line: String) -> Dictionary:
	if _marker_binding.is_empty() or _dialogic == null or _dialogic.paused \
			or not _caption_seek_result.is_empty() or is_reading_frontier_restoring() \
			or _dialogic.Inputs.auto_skip.enabled or _dialogic.Inputs.auto_advance.is_enabled():
		return _fail(&"reading_seek_unavailable", "ordinary transport at the exact source is required")
	var source := marker_source_identity()
	if not source.ok: return source
	var valid := validate_reading_entry(_requested_path, entry_label, lines, _marker_binding)
	if not valid.ok: return valid
	var indices := _reading_seek_indices(entry_label, lines, destination_line)
	if not indices.ok: return indices
	var native_lines: Array[Dictionary] = []
	for line: Dictionary in lines:
		native_lines.append({"line_id": line.line_id, "text": line.text})
	return {"ok": true, "value": {"identity": source.value, "entry_label": entry_label,
		"lines": native_lines, "destination": destination_line, "indices": indices.value}}
