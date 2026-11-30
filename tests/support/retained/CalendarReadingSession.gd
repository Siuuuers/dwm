extends "res://scripts/narrative/SoloReadingSession.gd"
## Historical Solo, Ending and Hospital catalogue formats used by the retained reader tests.

const CALENDAR_LEDGER := preload("res://tests/support/retained/CalendarCaptionLedger.gd")
const SAVED_OPERATION := preload("res://tests/support/retained/ReadingOperationFixture.gd")
const JSON_WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const AUTHORED := preload("res://tests/support/retained/SoloReadingCatalogue.gd")
var catalogue_schema_version := 1
var _selected_entries: Dictionary = {}
var pre_entry_id := ""
var marker_fingerprint := ""
var marker_entries: Dictionary = {}
var marker_frontier: Dictionary = {}

func _init() -> void:
	family = "solo"

func fork_catalogue() -> RefCounted:
	var sibling := super.fork_catalogue()
	sibling.catalogue_schema_version = catalogue_schema_version
	return sibling

func configure(document: Dictionary) -> Dictionary:
	if not catalogue.is_empty(): return _fail(&"reading_catalogue_already_configured")
	if typeof(document.get("schema_version")) == TYPE_INT and document.schema_version == 2:
		var authored := AUTHORED.compile(document)
		if not authored.ok: return authored
		var encoded := JSON_WRITER.stringify(document)
		if not encoded.ok: return encoded
		catalogue = authored.value.entries
		catalogue_schema_version = 2
		manifest = {"entries": []}
		for entry: Dictionary in document.entries:
			manifest.entries.append({"entry_id": entry.entry_id})
		FROZEN._freeze(catalogue)
		FROZEN._freeze(manifest)
		registry.make_read_only()
		_caption_variants_by_line.make_read_only()
		fingerprint = str(encoded.value).sha256_text()
		return {"ok": true}
	var hospital: bool = document.get("kind") == "hospital_reading_catalogue"
	var ending: bool = document.get("kind") == "ending_reading_catalogue"
	if not FROZEN._exact(document, ["kind", "schema_version", "entries"]) \
			or document.get("kind") not in ["solo_reading_catalogue", "hospital_reading_catalogue", "ending_reading_catalogue"] \
			or typeof(document.get("schema_version")) != TYPE_INT or document.schema_version != 1 \
			or not document.get("entries") is Array or document.entries.is_empty() \
			or (not ending and document.entries.size() != (1 if hospital else 2)):
		return _fail(&"reading_catalogue_invalid")
	var compiled := {}
	var beats: Array = []
	var entries: Array = []
	for row: Variant in document.entries:
		if not row is Dictionary or not FROZEN._exact(row, ["entry_id", "content_version", "lines"]) \
				or not row.get("entry_id") is String \
				or (not _ending_entry(row.entry_id) if ending else (not _hospital_entry(row.entry_id) if hospital else not row.entry_id.begins_with("dating.solo."))) \
				or typeof(row.get("content_version")) != TYPE_INT or row.content_version <= 0 \
				or not row.get("lines") is Array or row.lines.is_empty() or compiled.has(row.entry_id):
			return _fail(&"reading_catalogue_invalid")
		for line: Variant in row.lines:
			if not line is Dictionary or not FROZEN._exact(line, ["beat_id", "line_id", "text", "revision"]):
				return _fail(&"reading_catalogue_invalid")
			for field: String in ["beat_id", "line_id", "text", "revision"]:
				if not line[field] is String or line[field].strip_edges().is_empty():
					return _fail(&"reading_catalogue_invalid")
			beats.append({"beat_id": line.beat_id, "line_id": line.line_id,
				"owning_entry_id": row.entry_id, "presentation_signature": {
					"content_revision": line.revision, "variant_id": line.beat_id}})
		compiled[row.entry_id] = row
		entries.append({"entry_id": row.entry_id})
	var first: String = document.entries[0].entry_id
	if not hospital and not ending and (not first.ends_with(".pre_challenge") \
			or document.entries[1].entry_id != first.trim_suffix(".pre_challenge") + ".post_challenge"):
		return _fail(&"reading_catalogue_invalid")
	var registered := {"kind": "narrative_caption_registry", "schema_version": 1, "beats": beats}
	var entry_manifest := {"entries": entries}
	var checked := NarrativeCaptionRegistry.check_document(registered, compiled.keys())
	if not checked.ok: return checked
	var encoded := JSON_WRITER.stringify(document)
	if not encoded.ok: return encoded
	catalogue = compiled
	FROZEN._freeze(catalogue)
	family = "ending" if ending else ("hospital" if hospital else "solo")
	registry = registered
	FROZEN._freeze(registry)
	for beat: Dictionary in registry.beats:
		_caption_variants_by_line[beat.line_id] = beat
	manifest = entry_manifest
	FROZEN._freeze(manifest)
	_caption_variants_by_line.make_read_only()
	fingerprint = str(encoded.value).sha256_text()
	return {"ok": true}

func begin(completion_transaction_id: String, pre_entry: String) -> Dictionary:
	if ledger != null: return _fail(&"reading_session_already_initialized")
	if completion_transaction_id.is_empty() or not catalogue.has(pre_entry) \
			or (not _hospital_entry(pre_entry) if family == "hospital" else not pre_entry.ends_with(".pre_challenge")):
		return _fail(&"reading_session_invalid")
	var candidate := CALENDAR_LEDGER.new()
	var context := _session_context(completion_transaction_id, pre_entry)
	if catalogue_schema_version == 1:
		var initialized := candidate.initialize(completion_transaction_id, context, manifest, registry, true)
		if not initialized.ok: return initialized
	command_id = completion_transaction_id
	pre_entry_id = pre_entry
	ledger = candidate
	return {"ok": true}

func admit(entry_id: String, context: Dictionary) -> Dictionary:
	if ledger == null or not catalogue.has(entry_id): return _fail(&"reading_session_unavailable")
	var checked := _validate_frame(entry_id, context, command_id)
	if not checked.ok: return checked
	if catalogue_schema_version == 2:
		var selected := _admit_authored(entry_id, context)
		if not selected.ok: return selected
	else:
		var admitted := ledger.admit_entry_context(command_id, entry_id, context)
		if not admitted.ok: return admitted
	if latest_entry != entry_id:
		next_operation = {}
		marker_frontier = {}
	latest_entry = entry_id
	boundary = "line"
	return {"ok": true}

func _validated_reading_view(frontier: Dictionary) -> Dictionary:
	if ledger == null or latest_entry.is_empty(): return _fail(&"reading_session_unavailable")
	var saved := {"schema_version": 1, "catalogue_fingerprint": fingerprint,
		"boundary": boundary, "ledger": ledger.snapshot(), "frontier": frontier}
	if marker_entries.has(latest_entry):
		saved.schema_version = 4
		saved["marker_program_fingerprint"] = marker_fingerprint
		if boundary == "notification": saved.frontier = marker_frontier
		saved["next_operation"] = null if next_operation.is_empty() else next_operation
	elif family == "hospital":
		if not next_operation.is_empty(): return _fail(&"reading_next_unavailable")
		saved.schema_version = 3
		saved["family"] = family
	elif not next_operation.is_empty():
		saved.schema_version = 2
		saved["next_operation"] = next_operation
	var checked := validate_saved(saved, latest_entry)
	return {"ok": true, "value": saved} if checked.ok else checked

func _validate_base_saved(saved: Dictionary, entry_id: String) -> Dictionary:
	var fields := ["schema_version", "catalogue_fingerprint", "boundary", "ledger", "frontier"]
	if family == "hospital": fields.append("family")
	if not FROZEN._exact(saved, fields) \
			or typeof(saved.get("schema_version")) != TYPE_INT or saved.schema_version != (3 if family == "hospital" else 1) \
			or (family == "hospital" and (not saved.get("family") is String or saved.family != family)) \
			or not saved.get("catalogue_fingerprint") is String \
			or not saved.get("boundary") is String or saved.boundary not in ["line", "between_entries"] \
			or not saved.get("ledger") is Dictionary or not saved.get("frontier") is Dictionary:
		return _fail(&"reading_checkpoint_invalid")
	if saved.catalogue_fingerprint != fingerprint: return _fail(&"reading_catalogue_mismatch")
	var source: Dictionary = saved.ledger
	if not source.get("frozen_context") is Dictionary \
			or not source.frozen_context.get("completion_transaction_id") is String \
			or source.frozen_context.completion_transaction_id.is_empty() \
			or not source.get("entry_contexts") is Dictionary or not catalogue.has(entry_id):
		return _fail(&"reading_checkpoint_invalid")
	var first: Variant = source.frozen_context.get("entry_id" if family == "hospital" else "pre_entry_id")
	if not first is String or not catalogue.has(first) \
			or (not _hospital_entry(first) if family == "hospital" else not first.ends_with(".pre_challenge")) \
			or source.frozen_context != _session_context(source.frozen_context.completion_transaction_id, first):
		return _fail(&"reading_checkpoint_invalid")
	if family == "hospital" and (first != entry_id or not FROZEN._exact(source.entry_contexts, [entry_id])):
		return _fail(&"reading_context_invalid")
	var programs := _programs_for_frames(source.entry_contexts, source.frozen_context.completion_transaction_id)
	if not programs.ok: return programs
	if not source.entry_contexts.has(entry_id): return _fail(&"reading_context_invalid")
	if catalogue_schema_version == 2:
		var expected_frames := [pre_entry_for(entry_id)]
		if entry_id.ends_with(".post_challenge"): expected_frames.append(entry_id)
		if not FROZEN._exact(source.entry_contexts, expected_frames): return _fail(&"reading_context_invalid")
	var candidate := CALENDAR_LEDGER.new()
	var restored := candidate.restore_snapshot(source.frozen_context.completion_transaction_id,
		source.frozen_context, manifest, programs.value.registry, source, source.entry_contexts, true)
	if not restored.ok: return restored
	var expected: Array = []
	for entry: Dictionary in manifest.entries:
		if not programs.value.entries.has(entry.entry_id): continue
		for line: Dictionary in programs.value.entries[entry.entry_id].lines:
			expected.append({"entry_id": entry.entry_id, "line_id": line.line_id})
	if source.captions.is_empty() or source.captions.size() > expected.size(): return _fail(&"reading_sequence_invalid")
	for index: int in source.captions.size():
		var beat: Dictionary = source.captions[index].beat
		if beat.owning_entry_id != expected[index].entry_id or beat.line_id != expected[index].line_id:
			return _fail(&"reading_sequence_invalid")
	var tail: Dictionary = source.captions.back()
	if tail.beat.owning_entry_id != entry_id: return _fail(&"reading_frontier_invalid")
	if saved.boundary == "line":
		if not FROZEN._exact(saved.frontier, ["line_id", "publication_id"]) \
				or saved.frontier.get("line_id") != tail.beat.line_id \
				or saved.frontier.get("publication_id") != tail.publication_id:
			return _fail(&"reading_frontier_invalid")
	else:
		if not saved.frontier.is_empty() or tail.beat.line_id != programs.value.entries[entry_id].lines.back().line_id:
			return _fail(&"reading_frontier_invalid")
	return {"ok": true, "value": candidate, "programs": programs.value.entries, "registry": programs.value.registry}

func _programs_for_frames(frames: Dictionary, transaction_id: String) -> Dictionary:
	var selected := {}
	var beats: Array = []
	for key: Variant in frames:
		if not key is String or not catalogue.has(key) or not frames[key] is Dictionary:
			return _fail(&"reading_context_invalid")
		var context: Dictionary = frames[key]
		var checked := _validate_frame(key, context, transaction_id)
		if not checked.ok: return checked
		if catalogue_schema_version != 1:
			var programme := entry_program(key, context)
			if not programme.ok: return programme
			selected[key] = programme.value
	if catalogue_schema_version == 1:
		for key: String in catalogue: selected[key] = entry_program(key).value
		return {"ok": true, "value": {"entries": selected, "registry": registry}}
	var entry_ids := []
	for entry: Dictionary in manifest.entries:
		entry_ids.append(entry.entry_id)
		if selected.has(entry.entry_id): beats.append_array(selected[entry.entry_id].beats)
	var registered := {"kind": "narrative_caption_registry", "schema_version": 1, "beats": beats}
	var checked := NarrativeCaptionRegistry.check_document(registered, entry_ids)
	if not checked.ok: return checked
	return {"ok": true, "value": {"entries": selected, "registry": registered}}

func _admit_authored(entry_id: String, context: Dictionary) -> Dictionary:
	var source: Dictionary = ledger.snapshot()
	if _selected_entries.is_empty():
		if entry_id != pre_entry_id: return _fail(&"reading_context_invalid")
		source = {"session_token": command_id, "frozen_context": {
			"completion_transaction_id": command_id, "pre_entry_id": pre_entry_id},
			"entry_contexts": {}, "captions": []}
	elif source.entry_contexts.has(entry_id):
		if latest_entry != entry_id: return _fail(&"reading_context_invalid")
		return {"ok": true} if source.entry_contexts[entry_id] == context else _fail(&"caption_entry_context_conflict")
	elif entry_id != pre_entry_id.trim_suffix(".pre_challenge") + ".post_challenge" \
			or latest_entry != pre_entry_id or boundary != "between_entries":
		return _fail(&"reading_context_invalid")
	else:
		var completed_source := _validated_reading_view({})
		if not completed_source.ok: return completed_source
	source = source.merged({"entry_contexts": source.entry_contexts.merged({entry_id: context})}, true)
	var frames: Dictionary = source.entry_contexts
	var programs := _programs_for_frames(frames, command_id)
	if not programs.ok: return programs
	var candidate := CALENDAR_LEDGER.new()
	var copied := candidate.restore_snapshot(command_id, source.frozen_context, manifest,
		programs.value.registry, source, frames, true)
	if not copied.ok: return copied
	ledger = candidate
	_install_programs(programs.value.entries, programs.value.registry)
	return {"ok": true}

func _install_programs(entries: Dictionary, registered: Dictionary) -> void:
	_selected_entries = entries
	registry = registered
	FROZEN._freeze(_selected_entries)
	FROZEN._freeze(registry)
	_caption_variants_by_line = {}
	for beat: Dictionary in registry.beats: _caption_variants_by_line[beat.line_id] = beat

static func pre_entry_for(entry_id: String) -> String:
	return entry_id.trim_suffix(".post_challenge") + ".pre_challenge" if entry_id.ends_with(".post_challenge") else entry_id

static func _context_shape(context: Dictionary) -> bool:
	return FROZEN._exact(context, ["expected_stage", "playback_id", "role", "transaction_id", "presentation"]) \
		and context.get("role") == "dating_phase" and context.get("playback_id") is String \
		and not str(context.playback_id).is_empty() and context.get("presentation") is Dictionary

func _session_context(completion_transaction_id: String, first_entry: String) -> Dictionary:
	if family == "hospital":
		return {"family": family, "completion_transaction_id": completion_transaction_id, "entry_id": first_entry}
	return {"completion_transaction_id": completion_transaction_id, "pre_entry_id": first_entry}

func _validate_frame(entry_id: String, context: Dictionary, completion_transaction_id: String) -> Dictionary:
	if family == "hospital":
		if not FROZEN._exact(context, ["expected_stage", "playback_id", "role", "transaction_id", "presentation"]) \
				or context.get("role") != "hospital" or not context.get("playback_id") is String \
				or not str(context.playback_id).ends_with(":hospital") \
				or str(context.playback_id).trim_suffix(":hospital").strip_edges().is_empty() \
				or not context.get("presentation") is Dictionary:
			return _fail(&"reading_context_invalid")
	elif not _context_shape(context):
		return _fail(&"reading_context_invalid")
	var checked := FROZEN.validated_view(entry_id, context.presentation)
	if not checked.ok: return checked
	var stage := "hospital" if family == "hospital" else entry_id.get_slice(".", 4)
	if context.get("expected_stage") != stage or context.get("transaction_id") != completion_transaction_id + ":" + stage:
		return _fail(&"reading_context_invalid")
	if family == "hospital" and checked.value.fields.qualifying_cause != "schedule_done":
		return _fail(&"reading_context_invalid")
	return {"ok": true}

static func _ending_entry(entry_id: String) -> bool:
	return entry_id.begins_with("ending.") and FROZEN.schema_view(entry_id).get("ok", false)

static func _hospital_entry(entry_id: String) -> bool:
	for day: int in range(1, 8):
		if entry_id == "hospital.faint.day%d" % day: return true
	return false

func _validate_marker_saved(saved: Dictionary, entry_id: String) -> Dictionary:
	if not marker_entries.has(entry_id) or not SAVED_OPERATION.valid_marker_reading_shape(saved) \
			or saved.marker_program_fingerprint != marker_fingerprint: return _fail(&"reading_marker_checkpoint_invalid")
	if saved.next_operation != null:
		var checked := SAVED_OPERATION.validated_operation_view(saved, entry_id)
		if not checked.ok: return checked
		var plan: Dictionary = checked.value.plan
		var destination := SAVED_OPERATION._marker_projection_view(plan, "destination")
		var source := _validate_marker_base(plan.source_reading, entry_id)
		if not source.ok: return source
		var target := _validate_marker_base(destination, entry_id)
		if not target.ok: return target
		var route := _validate_marker_route(plan, destination)
		if not route.ok: return route
		return source if checked.value.phase == "source" else target
	return _validate_marker_base(saved, entry_id)

func _validate_marker_base(saved: Dictionary, entry_id: String) -> Dictionary:
	var base := {"schema_version": 1, "catalogue_fingerprint": saved.catalogue_fingerprint,
		"boundary": saved.boundary, "ledger": saved.ledger, "frontier": saved.frontier}
	if saved.boundary == "notification":
		var marker: Dictionary = marker_entries[entry_id]
		var anchor: Dictionary = saved.frontier.anchor
		if saved.frontier.event_id != marker.event_id or anchor.line_id != marker.after_line_id \
				or anchor.content_version != catalogue[entry_id].content_version: return _fail(&"reading_marker_position_invalid")
		base.boundary = "line"
		base.frontier = {"line_id": anchor.line_id, "publication_id": anchor.publication_id}
	return _validate_base_saved(base, entry_id)

func _marker_crossed(reading: Dictionary, entry_id: String) -> bool:
	var marker: Dictionary = marker_entries[entry_id]
	for row: Dictionary in reading.ledger.captions:
		if row.beat.owning_entry_id == entry_id and row.beat.line_id == marker.before_line_id: return true
	return reading.ledger.captions.back().beat.owning_entry_id == entry_id \
		and reading.boundary in ["notification", "between_entries"]

func _validate_marker_route(plan: Dictionary, destination: Dictionary) -> Dictionary:
	var source: Dictionary = plan.source_reading
	var crossed_before := _marker_crossed(source, plan.entry_id)
	var crossed_after := _marker_crossed(destination, plan.entry_id)
	if not crossed_before and crossed_after and plan.destination.kind != "notification": return _fail(&"reading_marker_bypassed")
	if crossed_before and plan.destination.kind == "notification": return _fail(&"reading_marker_repeated")
	if plan.destination.kind == "notification":
		var semantic: Dictionary = plan.destination.semantic
		var marker: Dictionary = marker_entries[plan.entry_id]
		for key: String in ["event_id", "ordinal", "predecessor", "kind", "payload"]:
			if not TRAVERSAL.EVENT._same_types(semantic[key], marker[key]) or semantic[key] != marker[key]:
				return _fail(&"reading_marker_registration_mismatch")
	return {"ok": true}

func validate_marker_receipts(saved: Dictionary, entry_id: String, receipts: Dictionary, run_id: String) -> Dictionary:
	var admitted := validate_saved(saved, entry_id)
	if not admitted.ok: return admitted
	var checked := TRAVERSAL.EVENT.validate_receipts(receipts)
	if not checked.ok: return checked
	if saved.get("next_operation") is Dictionary and saved.next_operation.schema_version == 2:
		var target: Dictionary = saved.next_operation.plan.destination
		if target.kind == "notification" and target.semantic.source.run_id != run_id:
			return _fail(&"reading_marker_receipt_conflict")
	for marked: String in marker_entries:
		var marker: Dictionary = marker_entries[marked]
		var key: String = str(JSON_WRITER.stringify([saved.ledger.session_token, marked]).value)
		var group: Dictionary = checked.value.occurrences.get(key, {})
		var passed: bool = saved.ledger.entry_contexts.has(marked) and _marker_crossed(saved, marked)
		if not passed:
			if not group.is_empty(): return _fail(&"reading_marker_receipt_ahead")
			continue
		if group.is_empty() or group.receipts.size() != 1 or group.source.run_id != run_id \
				or group.source.content_version != catalogue[marked].content_version: return _fail(&"reading_marker_receipt_missing")
		var receipt: Dictionary = group.receipts[0]
		var event: Dictionary = receipt.scene_event.semantic
		for field: String in ["event_id", "ordinal", "predecessor", "kind", "payload"]:
			if not TRAVERSAL.EVENT._same_types(event[field], marker[field]) or event[field] != marker[field]:
				return _fail(&"reading_marker_receipt_conflict")
		var anchor: Dictionary = receipt.scene_event.reading_anchor
		var expected := {}
		for row: Dictionary in saved.ledger.captions:
			if row.beat.owning_entry_id == marked and row.beat.line_id == marker.after_line_id:
				expected = {"session_id": saved.ledger.session_token, "entry_id": marked,
					"content_version": catalogue[marked].content_version, "catalogue_fingerprint": fingerprint,
					"publication_id": row.publication_id, "line_id": row.beat.line_id}
		if expected.is_empty() or not TRAVERSAL.EVENT._same_types(anchor, expected) or anchor != expected:
			return _fail(&"reading_marker_receipt_conflict")
		if marked == entry_id:
			var cursors: Array = [saved]
			if saved.get("next_operation") is Dictionary and saved.next_operation.schema_version == 2:
				cursors.append(saved.next_operation.plan.source_reading)
			for cursor: Dictionary in cursors:
				if cursor.boundary != "notification": continue
				if cursor.frontier.command_id != receipt.transaction_id or cursor.frontier.event_digest != receipt.request_fingerprint \
						or not TRAVERSAL.EVENT._same_types(cursor.frontier.anchor, anchor) or cursor.frontier.anchor != anchor:
					return _fail(&"reading_marker_receipt_conflict")
	return {"ok": true}


func capture_view(frontier: Dictionary) -> Dictionary:
	return _validated_reading_view(frontier)


func validate_saved(saved: Dictionary, entry_id: String) -> Dictionary:
	if marker_entries.has(entry_id) or saved.get("schema_version") == 4:
		return _validate_marker_saved(saved, entry_id)
	if family == "hospital": return _validate_base_saved(saved, entry_id)
	if typeof(saved.get("schema_version")) == TYPE_INT and saved.schema_version == 2:
		var operation := SAVED_OPERATION.validated_operation_view(saved, entry_id)
		if not operation.ok: return operation
		var admitted := {}
		for phase: String in ["source", "destination"]:
			var projected := SAVED_OPERATION.solo_projection_view(operation.value.plan, phase)
			var endpoint := _validate_base_saved(projected, entry_id)
			if not endpoint.ok: return endpoint
			if phase == operation.value.phase: admitted = endpoint
		return admitted
	return _validate_base_saved(saved, entry_id)


func prepare_next(frontier: Dictionary, is_witnessed: Callable) -> Dictionary:
	if family != "solo" or not is_witnessed.is_valid() or boundary != "line": return _fail(&"reading_next_unavailable")
	var source := _validated_reading_view(frontier)
	if not source.ok: return source
	var entries := catalogue if catalogue_schema_version == 1 else _selected_entries
	var lines: Array = entries[latest_entry].lines
	var index := -1
	for ordinal: int in lines.size():
		if lines[ordinal].line_id == frontier.line_id: index = ordinal
	if index < 0: return _fail(&"reading_frontier_invalid")
	var retained := ledger.snapshot()
	frontier.make_read_only()
	var candidate := (ledger as CALENDAR_LEDGER).fork_legacy_checkpoint()
	var traversed: Array = []
	var destination := {"kind": "completion", "caption": null}
	for ordinal: int in range(index + 1, lines.size()):
		var variant: Dictionary = _caption_variants_by_line[lines[ordinal].line_id]
		var witnessed: Variant = is_witnessed.call(variant)
		if typeof(witnessed) != TYPE_BOOL: return _fail(&"reading_next_witness_invalid")
		var allocation := candidate.allocate_publication(command_id, latest_entry)
		if not allocation.ok: return allocation
		var published := candidate.publish_caption(command_id, allocation.value, variant)
		if not published.ok: return published
		var row := {"publication_id": allocation.value, "beat": variant}
		if not witnessed:
			destination = {"kind": "line", "caption": row}
			break
		traversed.append(row)
	var plan := {"entry_id": latest_entry, "catalogue_fingerprint": fingerprint,
		"source_ledger": retained, "source_frontier": frontier,
		"traversed_captions": traversed, "destination": destination}
	var checked := SAVED_OPERATION.encode_plan(plan, 1)
	return {"ok": true, "value": plan} if checked.ok else checked


func project(frontier: Dictionary) -> Dictionary:
	var captured := _validated_reading_view(frontier)
	if not captured.ok: return captured
	var rows: Array[Dictionary] = []
	var entries := catalogue if catalogue_schema_version == 1 else _selected_entries
	for row: Dictionary in captured.value.ledger.captions:
		for line: Dictionary in entries[row.beat.owning_entry_id].lines:
			if line.line_id == row.beat.line_id:
				rows.append({"publication_id": row.publication_id, "beat_id": row.beat.beat_id,
					"line_id": line.line_id, "entry_id": row.beat.owning_entry_id, "text": line.text})
	frontier.make_read_only()
	return {"ok": true, "value": {"captions": rows, "frontier": frontier, "session_id": command_id}}


func restore(saved: Dictionary, entry_id: String) -> Dictionary:
	var checked := validate_saved(saved, entry_id)
	if not checked.ok: return checked
	ledger = checked.value
	if catalogue_schema_version == 2: _install_programs(checked.programs, checked.registry)
	command_id = saved.ledger.frozen_context.completion_transaction_id
	pre_entry_id = saved.ledger.frozen_context.get("entry_id" if family == "hospital" else "pre_entry_id")
	latest_entry = entry_id
	boundary = saved.boundary
	next_operation = saved.next_operation if saved.get("next_operation") is Dictionary else {}
	marker_frontier = saved.frontier if saved.boundary == "notification" else {}
	READ_ONLY.freeze(next_operation)
	READ_ONLY.freeze(marker_frontier)
	return {"ok": true}

func entry_program(entry_id: String, context: Dictionary = {}) -> Dictionary:
	if not catalogue.has(entry_id): return _fail(&"reading_entry_unavailable")
	if catalogue_schema_version == 1:
		return {"ok": true, "value": catalogue[entry_id].merged({"label": entry_id})}
	if not context.is_empty():
		if not _context_shape(context): return _fail(&"reading_context_invalid")
		return AUTHORED.select_view(catalogue[entry_id], context.presentation)
	if not _selected_entries.has(entry_id): return _fail(&"reading_context_unavailable")
	return {"ok": true, "value": _selected_entries[entry_id]}
