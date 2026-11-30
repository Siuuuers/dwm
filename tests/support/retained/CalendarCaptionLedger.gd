extends "res://scripts/narrative/NarrativeCaptionLedger.gd"
## Reads the multi-row calendar history format in archived playback fixtures.
const MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")

var _published: Dictionary = {}
var _entry_contexts_required := false

func fork_live() -> NarrativeCaptionLedger:
	var candidate = get_script().new()
	_fork_into(candidate)
	_published.make_read_only()
	candidate._published = _published
	candidate._entry_contexts_required = _entry_contexts_required
	return candidate

func fork_legacy_checkpoint() -> NarrativeCaptionLedger:
	var candidate := fork_live()
	candidate._publication_serial = _sequence.size()
	return candidate

static func prepare_registration(entry_manifest: Dictionary, registry: Dictionary) -> Dictionary:
	var checked := MANIFEST.validate_caption_registry(entry_manifest, registry)
	if not checked.ok: return checked
	return {"ok": true, "value": _index_owned_beats(registry.beats)}

func initialize(session_token: String, frozen_context: Dictionary,
		entry_manifest: Dictionary, registry: Dictionary, entry_contexts_required: bool = false) -> Dictionary:
	if not _session_token.is_empty(): return _fail(&"caption_session_already_initialized")
	if session_token.strip_edges().is_empty() or frozen_context.is_empty() \
			or not FROZEN._primitive(frozen_context):
		return _fail(&"caption_session_invalid")
	var checked := prepare_registration(entry_manifest, registry)
	if not checked.ok: return checked
	_entry_contexts_required = entry_contexts_required
	return initialize_scene(session_token, frozen_context, checked.value)

func admit_entry_context(session_token: String, entry_id: String, context: Dictionary,
		occurrence_id: String = "") -> Dictionary:
	if _session_token.is_empty(): return _fail(&"caption_session_uninitialized")
	if session_token != _session_token: return _fail(&"caption_foreign_session")
	if not _entry_contexts_required: return _fail(&"caption_entry_contexts_disabled")
	if not _has_registered_entry(entry_id): return _fail(&"caption_entry_unregistered")
	if not occurrence_id.is_empty() or context.is_empty() or not FROZEN._primitive(context):
		return _fail(&"caption_entry_context_invalid")
	return _retain_entry_frame(entry_id, context)

func restore_snapshot(session_token: String, frozen_context: Dictionary,
		entry_manifest: Dictionary, registry: Dictionary, saved: Dictionary,
		entry_contexts: Dictionary = {}, entry_contexts_required: bool = false) -> Dictionary:
	if not _session_token.is_empty(): return _fail(&"caption_session_already_initialized")
	var framed := entry_contexts_required
	if saved.has("entry_contexts") != framed: return _fail(&"caption_entry_context_mismatch")
	var fields := ["session_token", "frozen_context", "captions"]
	if framed: fields.append("entry_contexts")
	if not _has_exact_fields(saved, fields) \
			or not saved.session_token is String \
			or not saved.frozen_context is Dictionary or not saved.captions is Array:
		return _fail(&"caption_snapshot_invalid")
	if not FROZEN._primitive(saved.frozen_context): return _fail(&"caption_snapshot_invalid")
	if saved.session_token != session_token: return _fail(&"caption_foreign_session")
	if saved.frozen_context != frozen_context: return _fail(&"caption_context_mismatch")
	if framed:
		if not saved.entry_contexts is Dictionary: return _fail(&"caption_snapshot_invalid")
		for entry_id: Variant in saved.entry_contexts:
			if not entry_id is String or not saved.entry_contexts[entry_id] is Dictionary \
					or not FROZEN._primitive(saved.entry_contexts[entry_id]):
				return _fail(&"caption_entry_context_invalid")
		if saved.entry_contexts != entry_contexts: return _fail(&"caption_entry_context_mismatch")
	elif not entry_contexts.is_empty():
		return _fail(&"caption_entry_context_mismatch")
	var candidate = get_script().new()
	var initialized: Dictionary = candidate.initialize(session_token, frozen_context, entry_manifest, registry, framed)
	if not initialized.ok: return initialized
	for entry_id: Variant in entry_contexts:
		if not entry_id is String or not entry_contexts[entry_id] is Dictionary:
			return _fail(&"caption_entry_context_invalid")
		var admitted: Dictionary = candidate.admit_entry_context(session_token, entry_id, entry_contexts[entry_id])
		if not admitted.ok: return admitted
	for row: Variant in saved.captions:
		if not row is Dictionary or not _has_exact_fields(row, ["publication_id", "beat"]) \
				or not row.publication_id is String or not row.beat is Dictionary:
			return _fail(&"caption_snapshot_invalid")
		if not _has_exact_fields(row.beat, REGISTRY.FIELDS): return _fail(&"caption_registration_invalid")
		var admitted: Dictionary = candidate.publish_caption(session_token, row.publication_id, row.beat)
		if not admitted.ok: return admitted
		if admitted.value["duplicate"]: return _fail(&"caption_snapshot_duplicate")
	_session_token = candidate._session_token
	_frozen_context = candidate._frozen_context
	_entry_contexts_required = candidate._entry_contexts_required
	_entry_contexts = candidate._entry_contexts
	_registered = candidate._registered
	_registered_entries = candidate._registered_entries
	_by_line = candidate._by_line
	_published = candidate._published
	_sequence = candidate._sequence
	_publication_serial = _sequence.size()
	return {"ok": true}

func allocate_publication(session_token: String, entry_id: String, occurrence_id: String = "") -> Dictionary:
	var next := super.allocate_publication(session_token, entry_id, occurrence_id)
	while next.ok and _published.has(next.value): next = super.allocate_publication(session_token, entry_id, occurrence_id)
	return next

func _current_entry_frame(entry_id: String, occurrence_id: String) -> Dictionary:
	if not occurrence_id.is_empty(): return _fail(&"caption_entry_context_invalid")
	if _entry_contexts_required and not _entry_contexts.has(entry_id):
		return _fail(&"caption_entry_context_missing")
	return {"ok": true}

func _publication_ordinal(publication_id: String) -> int:
	return _published.get(publication_id, -1)

func _record_caption(publication_id: String, beat: Dictionary, _occurrence_id: String, _frame: Dictionary) -> Dictionary:
	var row := {"publication_id": publication_id, "beat": beat}
	row.make_read_only()
	if _published.is_read_only(): _published = _published.duplicate()
	_published[publication_id] = _sequence.size()
	if _sequence.is_read_only(): _sequence = _sequence.duplicate()
	_sequence.append(row)
	return {"ok": true, "value": {"duplicate": false, "ordinal": _sequence.size() - 1}}

func snapshot() -> Dictionary:
	_frozen_context.make_read_only()
	_sequence.make_read_only()
	_entry_contexts.make_read_only()
	var result := {"session_token": _session_token, "frozen_context": _frozen_context,
		"captions": _sequence}
	if _entry_contexts_required: result["entry_contexts"] = _entry_contexts
	result.make_read_only()
	return result
