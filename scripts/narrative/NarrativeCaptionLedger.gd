class_name NarrativeCaptionLedger
extends RefCounted

const FRONTIER_FIELDS := ["line_id", "publication_id"]
const REGISTRY := preload("res://scripts/narrative/NarrativeCaptionRegistry.gd")
const FROZEN := preload("res://scripts/narrative/FrozenPresentationContext.gd")
const CANONICAL_JSON := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const STRICT_JSON := preload("res://scripts/validation/StrictJson.gd")

static var _last_frame_key: Dictionary = {}

var _session_token := ""
var _frozen_context: Dictionary = {}
var _entry_contexts: Dictionary = {}
var _registered: Dictionary = {}
var _registered_entries: Dictionary = {}
var _by_line: Dictionary = {}
var _sequence: Array[Dictionary] = []
var _publication_serial := 0

func fork_live() -> NarrativeCaptionLedger:
	return _fork_into(NarrativeCaptionLedger.new())

func _fork_into(candidate: NarrativeCaptionLedger) -> NarrativeCaptionLedger:
	candidate._session_token = _session_token
	candidate._frozen_context = _frozen_context
	_entry_contexts.make_read_only()
	candidate._entry_contexts = _entry_contexts
	candidate._registered = _registered
	candidate._registered_entries = _registered_entries
	candidate._by_line = _by_line
	_sequence.make_read_only()
	candidate._sequence = _sequence
	candidate._publication_serial = _publication_serial
	return candidate

func matches_live_history(retained: NarrativeCaptionLedger) -> bool:
	if retained == null or _session_token != retained._session_token \
			or not is_same(_frozen_context, retained._frozen_context) \
			or _entry_contexts.size() != retained._entry_contexts.size() \
			or _sequence.size() != retained._sequence.size(): return false
	for key: Variant in _entry_contexts:
		if typeof(key) != TYPE_STRING or not _entry_contexts[key].is_read_only() \
				or not is_same(_entry_contexts[key], retained._entry_contexts.get(key)): return false
	for index: int in _sequence.size():
		if not _sequence[index].is_read_only() or not is_same(_sequence[index], retained._sequence[index]): return false
	return true

func initialize_scene(session_token: String, frozen_context: Dictionary, registration: NarrativeCaptionLedger) -> Dictionary:
	if not _session_token.is_empty(): return _fail(&"caption_session_already_initialized")
	if session_token.strip_edges().is_empty() or frozen_context.is_empty() \
			or not FROZEN._primitive(frozen_context):
		return _fail(&"caption_session_invalid")
	_session_token = session_token
	_frozen_context = frozen_context
	FROZEN._freeze(_frozen_context)
	_registered = registration._registered
	_registered_entries = registration._registered_entries
	_by_line = registration._by_line
	return {"ok": true}

static func _index_owned_beats(beats: Array) -> NarrativeCaptionLedger:
	var registration := NarrativeCaptionLedger.new()
	for beat: Dictionary in beats:
		FROZEN._freeze(beat)
		registration._registered[beat.beat_id] = beat
		registration._registered_entries[beat.owning_entry_id] = true
		registration._by_line[beat.line_id] = beat
	registration._registered.make_read_only()
	registration._registered_entries.make_read_only()
	registration._by_line.make_read_only()
	return registration

func admit_entry_context(session_token: String, entry_id: String, context: Dictionary,
		occurrence_id: String = "") -> Dictionary:
	if _session_token.is_empty(): return _fail(&"caption_session_uninitialized")
	if session_token != _session_token: return _fail(&"caption_foreign_session")
	if not _has_registered_entry(entry_id): return _fail(&"caption_entry_unregistered")
	var key := scene_frame_key(occurrence_id, entry_id)
	if key.is_empty() or not _valid_frame_fields(context, occurrence_id, entry_id):
		return _fail(&"caption_entry_context_invalid")
	return _retain_entry_frame(key, context)

func _retain_entry_frame(key: String, context: Dictionary) -> Dictionary:
	if _entry_contexts.has(key):
		if _entry_contexts[key] != context: return _fail(&"caption_entry_context_conflict")
		return {"ok": true}
	FROZEN._freeze(context)
	if _entry_contexts.is_read_only(): _entry_contexts = _entry_contexts.duplicate()
	_entry_contexts[key] = context
	return {"ok": true}

func allocate_publication(session_token: String, entry_id: String, occurrence_id: String = "") -> Dictionary:
	var checked := check_session_view(session_token, entry_id, occurrence_id)
	if not checked.ok: return checked
	if _publication_serial == 9223372036854775807: return _fail(&"caption_publication_exhausted")
	_publication_serial += 1
	var publication_id := "caption:%d" % _publication_serial
	return {"ok": true, "value": publication_id}

func check_session_view(session_token: String, entry_id: String, occurrence_id: String = "") -> Dictionary:
	if _session_token.is_empty(): return _fail(&"caption_session_uninitialized")
	if session_token != _session_token: return _fail(&"caption_foreign_session")
	if not _has_registered_entry(entry_id): return _fail(&"caption_entry_unregistered")
	return _current_entry_frame(entry_id, occurrence_id)

func _current_entry_frame(entry_id: String, occurrence_id: String) -> Dictionary:
	for key: String in _entry_contexts:
		var frame: Dictionary = _entry_contexts[key]
		if frame.playback_id == occurrence_id and frame.presentation.fields.entry_id == entry_id:
			return {"ok": true, "value": frame}
	return _fail(&"caption_entry_context_missing")

func _has_registered_entry(entry_id: String) -> bool:
	return _registered_entries.has(entry_id)

func publish_line(session_token: String, publication_id: String, entry_id: String, line_id: String,
		occurrence_id: String = "") -> Dictionary:
	var session := check_session_view(session_token, entry_id, occurrence_id)
	if not session.ok: return session
	if not _by_line.has(line_id): return _fail(&"caption_line_unregistered")
	var beat: Dictionary = _by_line[line_id]
	if beat.owning_entry_id != entry_id: return _fail(&"caption_line_foreign_entry")
	if publication_id.strip_edges().is_empty(): return _fail(&"caption_publication_invalid")
	return _publish(publication_id, beat, occurrence_id, beat, session)

func publish_caption(session_token: String, publication_id: String, beat: Dictionary,
		occurrence_id: String = "") -> Dictionary:
	if _session_token.is_empty(): return _fail(&"caption_session_uninitialized")
	if session_token != _session_token: return _fail(&"caption_foreign_session")
	if publication_id.strip_edges().is_empty(): return _fail(&"caption_publication_invalid")
	var admitted: Variant = _registered.get(beat.get("beat_id"))
	if not is_same(admitted, beat) and not REGISTRY.valid_beat(beat): return _fail(&"caption_registration_invalid")
	return _publish(publication_id, beat, occurrence_id, admitted, {})

func _publish(publication_id: String, beat: Dictionary, occurrence_id: String, admitted: Variant, session: Dictionary) -> Dictionary:
	var ordinal := _publication_ordinal(publication_id)
	if ordinal >= 0:
		var previous := _sequence[ordinal]
		if previous.beat != beat or previous.get("occurrence_id", "") != occurrence_id:
			return _fail(&"caption_publication_conflict")
		return {"ok": true, "value": {"duplicate": true, "ordinal": ordinal}}
	if not occurrence_id.is_empty() and not _sequence.is_empty() and publication_id.begins_with("caption:"):
		var previous_id: String = _sequence.back().publication_id
		if previous_id.begins_with("caption:") and publication_id.trim_prefix("caption:").is_valid_int() \
				and previous_id.trim_prefix("caption:").is_valid_int() \
				and int(publication_id.trim_prefix("caption:")) <= int(previous_id.trim_prefix("caption:")):
			return _fail(&"caption_publication_expired")
	if session.is_empty():
		if admitted == null: return _fail(&"caption_beat_unregistered")
		if admitted != beat: return _fail(&"caption_registration_mismatch")
		session = check_session_view(_session_token, beat.owning_entry_id, occurrence_id)
		if not session.ok: return session
	return _record_caption(publication_id, admitted, occurrence_id, session)

func _publication_ordinal(publication_id: String) -> int:
	return 0 if not _sequence.is_empty() and _sequence[0].publication_id == publication_id else -1

func _record_caption(publication_id: String, beat: Dictionary, occurrence_id: String, session: Dictionary) -> Dictionary:
	var row := {"publication_id": publication_id, "beat": beat, "occurrence_id": occurrence_id}
	row.make_read_only()
	_sequence = [row]
	if _entry_contexts.size() > 1:
		_entry_contexts = {scene_frame_key(occurrence_id, beat.owning_entry_id): session.value}
	if publication_id.begins_with("caption:") and publication_id.trim_prefix("caption:").is_valid_int():
		_publication_serial = maxi(_publication_serial, int(publication_id.trim_prefix("caption:")))
	return {"ok": true, "value": {"duplicate": false, "ordinal": 0}}

func is_current_occurrence(session_token: String, entry_id: String, frontier: Dictionary,
		occurrence_id: String = "") -> bool:
	if not _has_exact_fields(frontier, FRONTIER_FIELDS) \
			or not frontier.line_id is String or not frontier.publication_id is String:
		return false
	return matches_current_caption(session_token, entry_id, frontier.line_id, frontier.publication_id, occurrence_id)

func matches_current_caption(session_token: String, entry_id: String, line_id: String,
		publication_id: String, occurrence_id: String) -> bool:
	if _session_token.is_empty() or session_token != _session_token or _sequence.is_empty() \
			or line_id.is_empty() or publication_id.is_empty():
		return false
	var last: Dictionary = _sequence.back()
	return last.publication_id == publication_id and last.beat.line_id == line_id \
		and last.beat.owning_entry_id == entry_id and last.get("occurrence_id", "") == occurrence_id

func latest_frontier() -> Dictionary:
	if _sequence.is_empty(): return {}
	var tail: Dictionary = _sequence.back()
	return {"line_id": tail.beat.line_id, "publication_id": tail.publication_id}

func matches_snapshot(saved: Dictionary) -> bool:
	return snapshot() == saved

func snapshot() -> Dictionary:
	_frozen_context.make_read_only()
	_sequence.make_read_only()
	_entry_contexts.make_read_only()
	var result := {"session_token": _session_token, "frozen_context": _frozen_context,
		"captions": _sequence, "schema_version": 2, "entry_contexts": _entry_contexts}
	result.make_read_only()
	return result

static func scene_frame_key(occurrence_id: String, entry_id: String) -> String:
	var last := _last_frame_key
	if last.get("occurrence_id") == occurrence_id and last.entry_id == entry_id: return last.key
	if occurrence_id.strip_edges().is_empty() or entry_id.strip_edges().is_empty(): return ""
	var encoded := CANONICAL_JSON.stringify([occurrence_id, entry_id])
	if not encoded.get("ok", false): return ""
	_last_frame_key = {"occurrence_id": occurrence_id, "entry_id": entry_id, "key": encoded.value}
	return encoded.value

static func decode_scene_frame_key(key: String) -> Dictionary:
	var last := _last_frame_key
	if last.get("key") == key:
		return {"ok": true, "value": {"occurrence_id": last.occurrence_id, "entry_id": last.entry_id}}
	var decoded := STRICT_JSON._parse_value_document(key)
	if not decoded.get("ok", false) or not decoded.value is Array or decoded.value.size() != 2:
		return {"ok": false, "code": &"caption_entry_context_invalid"}
	var pair: Array = decoded.value
	if not pair[0] is String or not pair[1] is String \
			or scene_frame_key(pair[0], pair[1]) != key or key.is_empty():
		return {"ok": false, "code": &"caption_entry_context_invalid"}
	return {"ok": true, "value": {"occurrence_id": pair[0], "entry_id": pair[1]}}

static func valid_scene_frame(frame: Dictionary, occurrence_id: String, entry_id: String) -> bool:
	return not scene_frame_key(occurrence_id, entry_id).is_empty() and _valid_frame_fields(frame, occurrence_id, entry_id)

static func _valid_frame_fields(frame: Dictionary, occurrence_id: String, entry_id: String) -> bool:
	if not _has_exact_fields(frame, ["expected_stage", "playback_id", "role", "transaction_id", "presentation"]) \
			or frame.expected_stage != "scene" or frame.role != "scene" \
			or frame.playback_id != occurrence_id or not frame.transaction_id is String \
			or frame.transaction_id.strip_edges().is_empty() or not frame.presentation is Dictionary:
		return false
	var presentation: Dictionary = frame.presentation
	if not _has_exact_fields(presentation, ["schema_id", "schema_version", "fields"]) \
			or not presentation.schema_id is String or presentation.schema_id != "context.scene.%s.v1" % entry_id \
			or not presentation.schema_version is int or presentation.schema_version != 1 \
			or not presentation.fields is Dictionary:
		return false
	var fields: Dictionary = presentation.fields
	return _has_exact_fields(fields, ["entry_id", "entry_role", "occurrence_id", "admission_receipt_id"]) \
		and fields.entry_id == entry_id and fields.entry_role == "scene" \
		and fields.occurrence_id == occurrence_id and fields.admission_receipt_id is String \
		and not fields.admission_receipt_id.strip_edges().is_empty() and FROZEN._primitive(frame)

static func _scene_frame_view(frames: Dictionary, occurrence_id: String, entry_id: String) -> Dictionary:
	var key := scene_frame_key(occurrence_id, entry_id)
	if key.is_empty() or not frames.has(key):
		return {"ok": false, "code": &"caption_entry_context_missing"}
	if not frames[key] is Dictionary or not _valid_frame_fields(frames[key], occurrence_id, entry_id):
		return {"ok": false, "code": &"caption_entry_context_invalid"}
	return {"ok": true, "value": frames[key]}

static func _has_exact_fields(value: Dictionary, fields: Array) -> bool:
	if value.size() != fields.size(): return false
	for key: Variant in value:
		if not key is String or not fields.has(key): return false
	return true

func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code}

func restore_scene_snapshot(session_token: String, frozen_context: Dictionary, saved: Dictionary,
		entry_contexts: Dictionary, registration: NarrativeCaptionLedger) -> Dictionary:
	if not _session_token.is_empty(): return _fail(&"caption_session_already_initialized")
	if not _has_exact_fields(saved, ["schema_version", "session_token", "frozen_context", "entry_contexts", "captions"]) \
			or not saved.schema_version is int or saved.schema_version != 2 \
			or not saved.session_token is String or not saved.frozen_context is Dictionary \
			or not saved.entry_contexts is Dictionary or not saved.captions is Array:
		return _fail(&"caption_snapshot_invalid")
	if saved.session_token != session_token: return _fail(&"caption_foreign_session")
	if saved.frozen_context != frozen_context: return _fail(&"caption_context_mismatch")
	if saved.entry_contexts != entry_contexts: return _fail(&"caption_entry_context_mismatch")
	var candidate := NarrativeCaptionLedger.new()
	var initialized := candidate.initialize_scene(session_token, frozen_context, registration)
	if not initialized.ok: return initialized
	for key: Variant in entry_contexts:
		if not key is String or not entry_contexts[key] is Dictionary:
			return _fail(&"caption_entry_context_invalid")
		var decoded := decode_scene_frame_key(key)
		if not decoded.ok: return decoded
		var admitted := candidate.admit_entry_context(session_token, decoded.value.entry_id,
			entry_contexts[key], decoded.value.occurrence_id)
		if not admitted.ok: return admitted
	for row: Variant in saved.captions:
		if not row is Dictionary or not _has_exact_fields(row, ["publication_id", "occurrence_id", "beat"]) \
				or not row.publication_id is String or not row.occurrence_id is String or not row.beat is Dictionary:
			return _fail(&"caption_snapshot_invalid")
		var published := candidate.publish_caption(session_token, row.publication_id, row.beat, row.occurrence_id)
		if not published.ok: return published
		if published.value["duplicate"]: return _fail(&"caption_snapshot_duplicate")
	_session_token = candidate._session_token
	_frozen_context = candidate._frozen_context
	_entry_contexts = candidate._entry_contexts
	_registered = candidate._registered
	_registered_entries = candidate._registered_entries
	_by_line = candidate._by_line
	_sequence = candidate._sequence
	_publication_serial = _sequence.size()
	for row: Dictionary in _sequence:
		var publication: String = row.publication_id
		if publication.begins_with("caption:") and publication.trim_prefix("caption:").is_valid_int():
			_publication_serial = maxi(_publication_serial, int(publication.trim_prefix("caption:")))
	return {"ok": true}
