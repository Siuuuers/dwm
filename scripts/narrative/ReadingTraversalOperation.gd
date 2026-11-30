extends RefCounted

const JSON_WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const FROZEN := preload("res://scripts/narrative/FrozenPresentationContext.gd")
const REGISTRY := preload("res://scripts/narrative/NarrativeCaptionRegistry.gd")
const PHASES := ["source", "destination"]

static func _id(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()

static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code}


const EVENT := preload("res://scripts/domain/narrative/SceneEventContract.gd")

static func _matches_operation_projection(reading: Dictionary, expected: Dictionary) -> bool:
	if reading.size() != expected.size(): return false
	for key: String in reading:
		if key != "next_operation" and (not expected.has(key) or not _same(reading[key], expected[key])):
			return false
	return true

static func _hash(value: Variant) -> bool:
	if not value is String or value.length() != 64: return false
	for character: String in value:
		if character not in "0123456789abcdef": return false
	return true

const SCENE_LEDGER := preload("res://scripts/narrative/NarrativeCaptionLedger.gd")
const SCENE_READING_KEYS := ["schema_version", "registration_sha256", "entry_id", "occurrence_id",
	"program_index", "boundary", "ledger", "frontier", "next_operation"]

static func valid_scene_reading_shape(reading: Dictionary) -> bool:
	return _valid_scene_reading_shape(reading, {}, {})

static func _valid_scene_reading_shape(reading: Dictionary, publications: Dictionary,
		checked_frames: Dictionary) -> bool:
	if reading.size() != SCENE_READING_KEYS.size() + int(reading.has("player_progress")) \
			or not reading.has_all(SCENE_READING_KEYS) or not FROZEN._primitive(reading) \
			or typeof(reading.schema_version) != TYPE_INT or reading.schema_version != 5 \
			or not _hash(reading.registration_sha256) or not _id(reading.entry_id) or not _id(reading.occurrence_id) \
			or typeof(reading.program_index) != TYPE_INT or reading.program_index < 0 \
			or reading.boundary not in ["line", "control", "between_entries"] \
			or not reading.ledger is Dictionary or not reading.frontier is Dictionary \
			or (reading.next_operation != null and not reading.next_operation is Dictionary): return false
	if reading.has("player_progress") and not valid_player_progress(reading.player_progress): return false
	var retained: Dictionary = reading.ledger
	if not FROZEN._exact(retained, ["schema_version", "session_token", "frozen_context", "entry_contexts", "captions"]) \
			or typeof(retained.schema_version) != TYPE_INT or retained.schema_version != 2 \
			or not _id(retained.session_token) or not retained.frozen_context is Dictionary \
			or not retained.entry_contexts is Dictionary or not retained.captions is Array \
			 or retained.captions.size() > 1: return false
	if not _scene_frame_available(retained.entry_contexts, reading.occurrence_id, reading.entry_id, checked_frames): return false
	for row: Variant in retained.captions:
		if not _scene_row(row, publications, retained.entry_contexts, checked_frames): return false
	if reading.boundary == "line":
		if retained.captions.is_empty(): return false
		var tail: Dictionary = retained.captions.back()
		return tail.occurrence_id == reading.occurrence_id and tail.beat.owning_entry_id == reading.entry_id \
			and _same(reading.frontier, {"line_id": tail.beat.line_id, "publication_id": tail.publication_id})
	return reading.frontier.is_empty()

static func _scene_frame_available(frames: Dictionary, occurrence_id: String, entry_id: String,
		checked_frames: Dictionary) -> bool:
	if checked_frames.has(occurrence_id) and checked_frames[occurrence_id].has(entry_id): return true
	if not SCENE_LEDGER._scene_frame_view(frames, occurrence_id, entry_id).ok: return false
	if not checked_frames.has(occurrence_id): checked_frames[occurrence_id] = {}
	checked_frames[occurrence_id][entry_id] = true
	return true

static func _scene_row(row: Variant, publications: Dictionary, frames: Dictionary,
		checked_frames: Dictionary) -> bool:
	if not row is Dictionary or not FROZEN._exact(row, ["publication_id", "occurrence_id", "beat"]) \
			or not _id(row.publication_id) or not _id(row.occurrence_id) or not row.beat is Dictionary \
			or not REGISTRY.valid_beat(row.beat) or publications.has(row.publication_id): return false
	if not _scene_frame_available(frames, row.occurrence_id, row.beat.owning_entry_id, checked_frames): return false
	publications[row.publication_id] = true
	return true

static func _same(left: Variant, right: Variant) -> bool:
	return EVENT._same_types(left, right) and left == right

static func _validate_scene_plan_shape(plan: Dictionary) -> Dictionary:
	var keys := ["schema_version", "entry_id", "source_reading", "path", "traversed_captions", "destination"]
	if plan.has("paired_lines"):
		keys.append("paired_lines")
		if not plan.paired_lines is Dictionary: return _fail(&"reading_next_plan_invalid")
	if plan.has("major_checkpoint"):
		keys.append("major_checkpoint")
		if not plan.major_checkpoint is bool: return _fail(&"reading_next_plan_invalid")
	if not FROZEN._exact(plan, keys) \
			or not FROZEN._primitive(plan) or typeof(plan.schema_version) != TYPE_INT or plan.schema_version != 3 \
			or not _id(plan.entry_id) or not plan.source_reading is Dictionary \
			or not plan.path is Array or plan.path.is_empty() or not plan.traversed_captions is Array \
			or not plan.destination is Dictionary: return _fail(&"reading_next_plan_invalid")
	var source: Dictionary = plan.source_reading
	var publications := {}
	var checked_frames := {}
	if not _valid_scene_reading_shape(source, publications, checked_frames) or source.next_operation != null \
			or source.entry_id != plan.entry_id or source.boundary not in ["line", "control"]: return _fail(&"reading_next_source_invalid")
	if source.boundary == "control" and (plan.path.size() != 1 or not plan.traversed_captions.is_empty() \
			or plan.destination.get("kind") != "line"):
		return _fail(&"reading_next_source_invalid")
	var previous: int = source.program_index
	for edge: Variant in plan.path:
		if not edge is Dictionary or not FROZEN._exact(edge, ["from", "to"]) \
				or typeof(edge.from) != TYPE_INT or typeof(edge.to) != TYPE_INT \
				or edge.from != previous or edge.to < 0: return _fail(&"reading_next_path_invalid")
		previous = edge.to
	for row: Variant in plan.traversed_captions:
		if not _scene_row(row, publications, source.ledger.entry_contexts, checked_frames) \
				or row.occurrence_id != source.occurrence_id or row.beat.owning_entry_id != plan.entry_id: return _fail(&"reading_next_sequence_invalid")
	var target: Dictionary = plan.destination
	if not FROZEN._exact(target, ["kind", "program_index", "caption"]) \
			or target.kind not in ["line", "control", "completion"] \
			or typeof(target.program_index) != TYPE_INT or target.program_index != previous: return _fail(&"reading_next_destination_invalid")
	if target.kind == "line":
		if not _scene_row(target.caption, publications, source.ledger.entry_contexts, checked_frames) \
				or target.caption.occurrence_id != source.occurrence_id \
				or target.caption.beat.owning_entry_id != plan.entry_id: return _fail(&"reading_next_destination_invalid")
	elif target.caption != null: return _fail(&"reading_next_destination_invalid")
	return {"ok": true}

static func _scene_projection(plan: Dictionary, phase: String, published_ledger: Dictionary = {}) -> Dictionary:
	if phase == "source": return plan.source_reading
	var source: Dictionary = plan.source_reading
	var target: Dictionary = plan.destination
	var frontier := {}
	var boundary := "control" if target.kind == "control" else "between_entries"
	var ledger := published_ledger
	if target.kind == "line":
		boundary = "line"
		frontier = {"line_id": target.caption.beat.line_id, "publication_id": target.caption.publication_id}
	if ledger.is_empty():
		ledger = source.ledger
		if target.kind == "line" or not plan.traversed_captions.is_empty():
			var last: Dictionary = target.caption if target.kind == "line" else plan.traversed_captions.back()
			ledger = {"schema_version": ledger.schema_version, "session_token": ledger.session_token,
				"frozen_context": ledger.frozen_context, "entry_contexts": ledger.entry_contexts, "captions": [last]}
	var result := {"schema_version": source.schema_version, "registration_sha256": source.registration_sha256,
		"entry_id": source.entry_id, "occurrence_id": source.occurrence_id, "program_index": target.program_index,
		"boundary": boundary, "ledger": ledger, "frontier": frontier, "next_operation": source.next_operation}
	if source.has("player_progress"): result["player_progress"] = source.player_progress
	if result.has("player_progress") and (not plan.traversed_captions.is_empty() or target.kind == "line"):
		result.player_progress = writable_player_progress(result.player_progress)
		for row: Dictionary in plan.traversed_captions:
			append_player_caption(result.player_progress, row.beat.owning_entry_id, row.beat.line_id,
				result.player_progress.story_day)
			if plan.get("paired_lines", {}).has(row.beat.line_id):
				append_player_caption(result.player_progress, row.beat.owning_entry_id,
					plan.paired_lines[row.beat.line_id], result.player_progress.story_day)
		if plan.destination.kind == "line":
			var beat: Dictionary = plan.destination.caption.beat
			append_player_caption(result.player_progress, beat.owning_entry_id, beat.line_id,
				result.player_progress.story_day, plan.get("major_checkpoint", false))
			if plan.get("paired_lines", {}).has(beat.line_id):
				append_player_caption(result.player_progress, beat.owning_entry_id,
					plan.paired_lines[beat.line_id], result.player_progress.story_day)
	return result

static func valid_player_progress(value: Variant) -> bool:
	if not value is Dictionary or not FROZEN._exact(value, ["story_day", "recovery_anchor", "history_sections"]) \
			or typeof(value.story_day) != TYPE_INT or value.story_day < 1 or value.story_day > 7 \
			or not value.recovery_anchor is Dictionary \
			or not FROZEN._exact(value.recovery_anchor, ["entry_id", "line_id"]) \
			or not _id(value.recovery_anchor.entry_id) or not _id(value.recovery_anchor.line_id) \
			or not value.history_sections is Array or value.history_sections.is_empty() or value.history_sections.size() > 3:
		return false
	for section: Variant in value.history_sections:
		if not section is Dictionary or not FROZEN._exact(section, ["checkpoint_id", "last_line_id"]) \
				or not _id(section.checkpoint_id) or not _id(section.last_line_id): return false
	return true

static func writable_player_progress(progress: Dictionary) -> Dictionary:
	var result := progress.duplicate()
	if not result.is_empty():
		result.history_sections = progress.history_sections.duplicate()
	return result

static func append_player_caption(progress: Dictionary, entry_id: String, line_id: String,
		day: int, major: bool = false) -> void:
	if progress.is_empty():
		progress.merge({"story_day": day, "recovery_anchor": {"entry_id": entry_id, "line_id": line_id},
			"history_sections": [{"checkpoint_id": line_id, "last_line_id": line_id}]})
		return
	if major or day > progress.story_day:
		var anchor := {"entry_id": entry_id, "line_id": line_id}
		if progress.recovery_anchor != anchor:
			progress.recovery_anchor = anchor
			progress.history_sections.append({"checkpoint_id": line_id, "last_line_id": line_id})
			if progress.history_sections.size() > 3: progress.history_sections.pop_front()
	progress.story_day = maxi(progress.story_day, day)
	var tail: Dictionary = progress.history_sections.back()
	if tail.last_line_id != line_id:
		progress.history_sections[-1] = {"checkpoint_id": tail.checkpoint_id, "last_line_id": line_id}

static func _validate_scene_operation(reading: Dictionary, entry_id: String) -> Dictionary:
	if not valid_scene_reading_shape(reading) or not reading.next_operation is Dictionary: return _fail(&"reading_next_operation_invalid")
	var operation: Dictionary = reading.next_operation
	if not FROZEN._exact(operation, ["schema_version", "operation_id", "phase", "plan"]) \
			or typeof(operation.schema_version) != TYPE_INT or operation.schema_version != 3 \
			or not operation.phase is String or not operation.plan is Dictionary: return _fail(&"reading_next_operation_invalid")
	if operation.phase not in PHASES: return _fail(&"reading_next_phase_invalid")
	var checked := _validate_scene_plan_shape(operation.plan)
	if not checked.ok: return checked
	var encoded := JSON_WRITER.stringify(operation.plan)
	if not encoded.ok: return _fail(&"reading_next_plan_invalid")
	if not operation.operation_id is String or operation.operation_id != str(encoded.value).sha256_text() or operation.plan.entry_id != entry_id:
		return _fail(&"reading_next_operation_mismatch")
	var expected: Dictionary = _scene_projection(operation.plan, operation.phase)
	if not _matches_operation_projection(reading, expected): return _fail(&"reading_next_projection_mismatch")
	return {"ok": true, "value": operation}

static func validated_scene_opposite_view(reading: Dictionary, entry_id: String, nodes: Array) -> Dictionary:
	var checked := _validate_scene_operation(reading, entry_id)
	if not checked.ok: return checked
	var operation: Dictionary = checked.value
	var plan: Dictionary = operation.plan
	var path := _validate_scene_path(plan, nodes)
	if not path.ok: return path
	var phase := "destination" if operation.phase == "source" else "source"
	return {"ok": true, "value": _scene_projection(plan, phase)}

static func validate_scene_path(plan: Dictionary, nodes: Array) -> Dictionary:
	var checked := _validate_scene_plan_shape(plan)
	if not checked.ok: return checked
	return _validate_scene_path(plan, nodes)

static func _validate_scene_path(plan: Dictionary, nodes: Array) -> Dictionary:
	var source: Dictionary = plan.source_reading
	if source.program_index >= nodes.size() or not nodes[source.program_index] is Dictionary:
		return _fail(&"reading_next_source_invalid")
	var source_node: Dictionary = nodes[source.program_index]
	if source.boundary == "control":
		if source_node.get("kind") != "control": return _fail(&"reading_next_source_invalid")
	elif source_node.get("kind") != "caption" or source_node.get("line_id") != source.frontier.line_id:
		return _fail(&"reading_next_source_invalid")
	var pairs := {}
	for edge: Dictionary in plan.path:
		if edge.to < nodes.size() and nodes[edge.to].has("self_talk"):
			pairs[nodes[edge.to].line_id] = nodes[edge.to].self_talk.line_id
	if plan.get("paired_lines", {}) != pairs:
		return _fail(&"reading_next_path_invalid")
	var expected_lines: Array = []
	var stopped := false
	var visited := {}
	for ordinal: int in plan.path.size():
		var edge: Dictionary = plan.path[ordinal]
		if stopped or edge.from >= nodes.size() or edge.to >= nodes.size(): return _fail(&"reading_next_path_invalid")
		var node: Dictionary = nodes[edge.from]
		var leaving_control: bool = source.boundary == "control" and ordinal == 0 and node.get("kind") == "control"
		if (not leaving_control and node.get("kind") not in ["caption", "jump"]) \
				or (edge.from + 1 if leaving_control else node.get("next")) != edge.to:
			return _fail(&"reading_next_path_invalid")
		var target: Dictionary = nodes[edge.to]
		if target.kind == "caption": expected_lines.append(target.line_id)
		elif target.kind in ["control", "completion"]: stopped = true
		var backward_caption: bool = node.kind == "jump" and edge.to <= edge.from and target.kind == "caption"
		if node.kind == "jump" and edge.to <= edge.from:
			if target.kind != "caption": return _fail(&"reading_next_path_invalid")
			stopped = true
		if visited.has(edge.to) and not backward_caption: return _fail(&"reading_next_path_invalid")
		visited[edge.to] = true
	var destination: Dictionary = nodes[plan.destination.program_index]
	var expected_kind: String = "line" if destination.kind == "caption" else destination.kind
	if expected_kind != plan.destination.kind: return _fail(&"reading_next_destination_invalid")
	var rows: Array = plan.traversed_captions
	if plan.destination.kind == "line": rows = rows + [plan.destination.caption]
	if rows.size() != expected_lines.size(): return _fail(&"reading_next_sequence_invalid")
	for index: int in rows.size():
		if rows[index].beat.line_id != expected_lines[index]: return _fail(&"reading_next_sequence_invalid")
	return {"ok": true}

