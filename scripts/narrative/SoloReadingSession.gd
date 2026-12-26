extends RefCounted
const READ_ONLY := preload("res://scripts/domain/ReadOnlyData.gd")
const LEDGER := preload("res://scripts/narrative/NarrativeCaptionLedger.gd")
const FROZEN := preload("res://scripts/narrative/FrozenPresentationContext.gd")
const HISTORY := preload("res://scripts/narrative/SceneReadingHistory.gd")
const TRAVERSAL := preload("res://scripts/narrative/ReadingTraversalOperation.gd")

const PLAYER_READING_KEYS := ["schema_version", "registration_sha256", "entry_id", "occurrence_id", "boundary",
	"position_id", "session_token", "publication_serial", "captions", "story_day", "recovery_anchor", "history_sections"]

var catalogue: Dictionary = {}
var family := ""
var fingerprint := ""
var registry: Dictionary = {}
var manifest: Dictionary = {}
var ledger: NarrativeCaptionLedger
var command_id := ""
var latest_entry := ""
var boundary := "between_entries"
var _caption_variants_by_line: Dictionary = {}
var next_operation: Dictionary = {}

var scene_occurrence := ""
var scene_index := 0
var _scene_programmes: Dictionary = {}
var _scene_bundle: Dictionary = {}
var _scene_tables: Dictionary = {}
var _scene_registration: NarrativeCaptionLedger
var player_progress: Dictionary = {}
var _progress_publication := 0
var _pending_checkpoint := false
static var _prepared_scene_configuration: Dictionary = {}

func configure_scene() -> Dictionary:
	var timing := preload("res://scripts/narrative/SceneValidationTiming.gd")
	var started_us: int = timing.start_sample()
	if started_us < 0: return _configure_scene_observed_body()
	var result: Dictionary = _configure_scene_observed_body()
	timing.finish_sample("configuration", started_us, bool(result.get("ok", false)))
	return result

func _configure_scene_observed_body() -> Dictionary:
	if not catalogue.is_empty() or ledger != null: return _fail(&"reading_catalogue_already_configured")
	var owner := preload("res://scripts/narrative/DialogicEntryManifest.gd")
	var selected := owner.scene_contract_tables()
	if not selected.ok: return selected
	var bundle: Dictionary = selected.bundle
	var cacheable: bool = not ProjectSettings.get_setting("dialogic/translation/enabled", false)
	var prepared := {}
	if cacheable and is_same(_prepared_scene_configuration.get("bundle"), bundle):
		prepared = _prepared_scene_configuration
	else:
		var entries := {}
		for entry: Dictionary in bundle.entry_manifest.entries: entries[entry.entry_id] = entry
		var compiled_catalogue := {}
		var beats: Array = []
		for entry: Dictionary in bundle.caption_registry.entries:
			var row := {"entry_id": entry.entry_id, "label": entry.entry_id, "lines": entry.lines,
				"content_version": entries[entry.entry_id].content_version}
			row.make_read_only()
			compiled_catalogue[entry.entry_id] = row
			for line: Dictionary in entry.lines:
				var beat := {"beat_id": line.beat_id, "line_id": line.line_id, "owning_entry_id": entry.entry_id,
					"presentation_signature": {"content_revision": line.revision, "variant_id": line.beat_id}}
				beats.append(beat)
		prepared = {"bundle": bundle, "manifest": bundle.entry_manifest,
			"catalogue": compiled_catalogue,
			"registry": {"kind": "narrative_caption_registry", "schema_version": 1, "beats": beats}}
		var checked := NarrativeCaptionRegistry.check_document(prepared.registry, entries)
		if not checked.ok: return checked
		prepared["registration"] = LEDGER._index_owned_beats(beats)
		compiled_catalogue.make_read_only()
		beats.make_read_only()
		prepared.registry.make_read_only()
		prepared.make_read_only()
		if cacheable: _prepared_scene_configuration = prepared
	family = "scene"
	fingerprint = selected.value.fingerprint
	manifest = prepared.manifest
	catalogue = prepared.catalogue
	registry = prepared.registry
	_scene_registration = prepared.registration
	_scene_bundle = bundle
	_scene_tables = selected.value
	_caption_variants_by_line = _scene_registration._by_line
	return {"ok": true}

func _ensure_scene_programme(entry_id: String) -> Dictionary:
	if _scene_programmes.has(entry_id): return {"ok": true}
	var programme: Dictionary = _scene_tables.entries.get(entry_id, {})
	if programme.is_empty(): return _content_error("Missing passage: " + entry_id, {"entry_id": entry_id})
	var path := DialogicEntryManifest.scene_timeline_path(manifest, entry_id)
	var compiled: Dictionary = DialogicEntryManifest.runtime_adapter_script().compile_runtime_scene_programme(path,
		entry_id, programme.markers)
	if not compiled.ok: return compiled
	READ_ONLY.freeze(compiled.value)
	if _scene_programmes.is_read_only(): _scene_programmes = _scene_programmes.duplicate()
	_scene_programmes[entry_id] = compiled.value
	return {"ok": true}

func fork_catalogue() -> RefCounted:
	var sibling: RefCounted = get_script().new()
	sibling.family = family
	sibling.fingerprint = fingerprint
	sibling.manifest = manifest
	sibling.catalogue = catalogue
	sibling.registry = registry
	sibling._caption_variants_by_line = _caption_variants_by_line
	return sibling

func _fork_scene_configuration() -> RefCounted:
	var sibling := fork_catalogue()
	_scene_programmes.make_read_only()
	sibling._scene_programmes = _scene_programmes
	sibling._scene_registration = _scene_registration
	sibling._scene_bundle = _scene_bundle
	sibling._scene_tables = _scene_tables
	return sibling

func _fork_scene_ledger() -> RefCounted:
	var sibling := _fork_scene_configuration()
	sibling.ledger = ledger.fork_live()
	sibling.command_id = command_id
	sibling.latest_entry = latest_entry
	sibling.scene_occurrence = scene_occurrence
	return sibling

func _fork_scene_live() -> RefCounted:
	var sibling := _fork_scene_ledger()
	sibling.scene_index = scene_index
	sibling.boundary = boundary
	READ_ONLY.freeze(next_operation)
	READ_ONLY.freeze(player_progress)
	sibling.next_operation = next_operation
	sibling.player_progress = player_progress
	sibling._progress_publication = _progress_publication
	sibling._pending_checkpoint = _pending_checkpoint
	return sibling

func _matches_scene_live(retained: RefCounted) -> bool:
	return retained != null and family == "scene" and retained.family == "scene" \
		and fingerprint == retained.fingerprint and command_id == retained.command_id \
		and latest_entry == retained.latest_entry and scene_occurrence == retained.scene_occurrence \
		and scene_index == retained.scene_index and boundary == retained.boundary \
		and _progress_publication == retained._progress_publication and _pending_checkpoint == retained._pending_checkpoint \
		and ledger != null and ledger.matches_live_history(retained.ledger) \
		and TRAVERSAL._same(next_operation, retained.next_operation) \
		and TRAVERSAL._same(player_progress, retained.player_progress)

func _retain_scene_live(reading: Dictionary) -> Dictionary:
	var retained := _fork_scene_live()
	var frontier: Dictionary = retained.ledger.latest_frontier() if retained.boundary == "line" else {}
	var captured: Dictionary = retained.capture_view(frontier)
	if not captured.ok or not TRAVERSAL._same(captured.value, reading): return _fail(&"reading_session_changed")
	FROZEN._freeze(captured.value)
	return {"ok": true, "value": retained, "reading": captured.value}

func _apply_scene_transition(plan: Dictionary) -> Dictionary:
	var reading := TRAVERSAL._scene_projection(plan, "destination", ledger.snapshot())
	READ_ONLY.freeze(reading)
	scene_index = reading.program_index
	boundary = reading.boundary
	player_progress = reading.get("player_progress", {})
	_pending_checkpoint = player_progress.is_empty()
	_progress_publication = _scene_publication_high_water(reading.ledger.captions) if not player_progress.is_empty() else 0
	return reading

func begin_scene(session_token: String) -> Dictionary:
	if family != "scene" or ledger != null or session_token.strip_edges().is_empty(): return _fail(&"reading_session_invalid")
	var candidate := LEDGER.new()
	var context := {"family": "scene", "session_token": session_token, "registration_sha256": fingerprint}
	context.make_read_only()
	var initialized := candidate.initialize_scene(session_token, context, _scene_registration)
	if not initialized.ok: return initialized
	ledger = candidate
	command_id = session_token
	return {"ok": true}

func admit_scene(entry_id: String, context: Dictionary, index: int = 0) -> Dictionary:
	if family != "scene" or ledger == null or not catalogue.has(entry_id): return _fail(&"reading_session_unavailable")
	var prepared := _ensure_scene_programme(entry_id)
	if not prepared.ok: return prepared
	var occurrence: String = str(context.get("playback_id", ""))
	if not LEDGER.valid_scene_frame(context, occurrence, entry_id) or index < 0 \
			or index >= _scene_programmes[entry_id].nodes.size() or _scene_programmes[entry_id].nodes[index].kind != "caption":
		return _fail(&"reading_context_invalid")
	var line_id: String = _scene_programmes[entry_id].nodes[index].line_id
	if not _caption_variants_by_line.has(line_id):
		return _content_error("Unregistered dialogue ID: " + line_id, {"entry_id": entry_id, "line_id": line_id})
	var admitted := ledger.admit_entry_context(command_id, entry_id, context, occurrence)
	if not admitted.ok: return admitted
	if not latest_entry.is_empty() and boundary == "control":
		_pending_checkpoint = _pending_checkpoint or _is_major_marker(_scene_programmes[latest_entry].nodes[scene_index].marker_id)
	_pending_checkpoint = _pending_checkpoint or player_progress.is_empty() \
		or _story_day(latest_entry if not latest_entry.is_empty() else player_progress.recovery_anchor.entry_id) != _story_day(entry_id)
	latest_entry = entry_id
	scene_occurrence = occurrence
	scene_index = index
	boundary = "line"
	next_operation = {}
	return {"ok": true}

func accept_scene_publication(index: int, frontier: Dictionary) -> Dictionary:
	if family != "scene" or boundary != "line" or ledger == null \
			or not _scene_programmes.has(latest_entry) \
			or not ledger.is_current_occurrence(command_id, latest_entry, frontier, scene_occurrence):
		return _fail(&"reading_frontier_invalid")
	var nodes: Array = _scene_programmes[latest_entry].nodes
	if scene_index < 0 or scene_index >= nodes.size() or index < 0 or index >= nodes.size() \
			or nodes[scene_index].kind != "caption" or nodes[index].kind != "caption" \
			or nodes[index].line_id != frontier.line_id:
		return _fail(&"reading_frontier_invalid")
	var cursor: int = nodes[scene_index].next
	var visited := {}
	while cursor >= 0 and cursor < nodes.size():
		var node: Dictionary = nodes[cursor]
		if node.kind == "caption":
			if cursor != index: return _fail(&"reading_frontier_invalid")
			scene_index = index
			next_operation = {}
			return {"ok": true}
		if node.kind != "jump" or visited.has(cursor): break
		visited[cursor] = true
		cursor = node.next
	return _fail(&"reading_frontier_invalid")

func _update_scene_progress() -> Dictionary:
	if ledger == null or latest_entry.is_empty(): return _fail(&"reading_session_unavailable")
	var highest := _progress_publication
	for row: Dictionary in ledger._sequence:
		var serial := _scene_publication_serial(row.publication_id)
		if serial <= _progress_publication: continue
		highest = maxi(highest, serial)
		if row.occurrence_id == scene_occurrence and row.beat.owning_entry_id == latest_entry:
			if player_progress.is_read_only(): player_progress = TRAVERSAL.writable_player_progress(player_progress)
			TRAVERSAL.append_player_caption(player_progress, latest_entry, row.beat.line_id,
				_story_day(latest_entry), _pending_checkpoint)
			var thought: Dictionary = _scene_programmes[latest_entry].thoughts.get(row.beat.line_id, {})
			if not thought.is_empty():
				TRAVERSAL.append_player_caption(player_progress, latest_entry, thought.line_id, _story_day(latest_entry))
			_pending_checkpoint = false
	_progress_publication = highest
	return {"ok": true}

func _capture_scene(frontier: Dictionary, operation: Variant = null) -> Dictionary:
	var updated := _update_scene_progress()
	if not updated.ok: return updated
	var saved := {"schema_version": 5, "registration_sha256": fingerprint, "entry_id": latest_entry,
		"occurrence_id": scene_occurrence, "program_index": scene_index, "boundary": boundary,
		"ledger": ledger.snapshot(), "frontier": frontier, "player_progress": player_progress,
		"next_operation": operation}
	return {"ok": true, "value": saved}

func _story_day(entry_id: String) -> int:
	return int(_scene_bundle.get("scene_programme", {}).get("story_days", {}).get(entry_id,
		player_progress.get("story_day", 1)))

func _is_major_marker(marker_id: String) -> bool:
	var registered: Dictionary = _scene_tables.markers.get(marker_id, {})
	return not registered.is_empty() and registered.marker.kind in ["thought.pass", "thought.options", "challenge.end", "challenge.recall"]

func mark_next_caption_as_checkpoint() -> void:
	_pending_checkpoint = true

static func project_player_checkpoint(checkpoint: Dictionary) -> Dictionary:
	var projected := player_checkpoint_view(checkpoint)
	if projected.ok: READ_ONLY.freeze(projected.value)
	return projected

static func player_checkpoint_view(checkpoint: Dictionary) -> Dictionary:
	if checkpoint.get("stage") != "scene": return {"ok": true, "value": checkpoint}
	var reading: Variant = checkpoint.get("reading_session")
	if not reading is Dictionary or reading.get("schema_version") not in [5, 7]:
		return _fail(&"reading_checkpoint_invalid")
	var session: RefCounted = load("res://scripts/narrative/SoloReadingSession.gd").new()
	var configured: Dictionary = session.configure_scene()
	if not configured.ok: return configured
	if reading.schema_version == 7:
		var checked: Dictionary = session.restore_player(reading, str(checkpoint.get("entry_id", "")))
		if not checked.ok: return checked
		return {"ok": true, "value": checkpoint}
	if reading.entry_id != checkpoint.get("entry_id"): return _fail(&"reading_checkpoint_invalid")
	var prepared: Dictionary = session._ensure_scene_programme(reading.entry_id)
	if not prepared.ok: return prepared
	var projected: Dictionary = session._project_player_reading(reading)
	if not projected.ok: return projected
	return {"ok": true, "value": checkpoint.merged({"reading_session": projected.value}, true)}

static func normalize_player_checkpoint(checkpoint: Dictionary, validate_original: bool = false) -> Dictionary:
	if validate_original:
		var expanded := expanded_checkpoint_view(checkpoint)
		if not expanded.ok: return expanded
		if expanded.has("session") and checkpoint.reading_session.boundary == "line":
			return expanded.session._normalize_player_checkpoint(checkpoint, true)
	var session: RefCounted = load("res://scripts/narrative/SoloReadingSession.gd").new()
	return session._normalize_player_checkpoint(checkpoint)

func _normalize_player_checkpoint(checkpoint: Dictionary, restored_line: bool = false) -> Dictionary:
	var saved: Variant = checkpoint.get("reading_session")
	if not saved is Dictionary or saved.get("schema_version") != 7:
		return _fail(&"reading_checkpoint_invalid")
	if not FROZEN._exact(checkpoint, ["entry_id", "content_version", "manifest_fingerprint", "frozen_context",
			"transaction_id", "stage", "reading_session"]) or checkpoint.stage != "scene" \
			or typeof(checkpoint.content_version) != TYPE_INT or checkpoint.content_version < 1 \
			or not checkpoint.frozen_context is Dictionary \
			or checkpoint.manifest_fingerprint != saved.get("registration_sha256") \
			or checkpoint.transaction_id != checkpoint.frozen_context.get("transaction_id"):
		return _fail(&"reading_checkpoint_invalid")
	if not FROZEN._exact(saved, PLAYER_READING_KEYS) or saved.get("entry_id") != checkpoint.get("entry_id") \
			or not TRAVERSAL._hash(saved.registration_sha256) \
			or not saved.entry_id is String or saved.entry_id.is_empty() \
			or saved.boundary not in ["line", "control", "between_entries"] \
			or not saved.position_id is String or saved.position_id.is_empty() \
			or not saved.occurrence_id is String or saved.occurrence_id.is_empty() \
			or not saved.session_token is String or saved.session_token.is_empty() \
			or typeof(saved.publication_serial) != TYPE_INT or saved.publication_serial <= 0 \
			or saved.publication_serial == 9223372036854775807 \
			or not saved.captions is Array or saved.captions.size() != 1:
		return _fail(&"reading_checkpoint_invalid")
	if not LEDGER.valid_scene_frame(checkpoint.frozen_context, saved.occurrence_id, saved.entry_id):
		return _fail(&"reading_context_invalid")
	if checkpoint.transaction_id != saved.occurrence_id \
			or checkpoint.frozen_context.presentation.fields.admission_receipt_id != saved.occurrence_id:
		return _fail(&"reading_context_invalid")
	var tail: Variant = saved.captions[0]
	if not tail is Dictionary or not FROZEN._exact(tail, ["line_id", "publication_id"]) \
			or not tail.line_id is String or tail.line_id.is_empty() \
			or tail.publication_id != "caption:%d" % saved.publication_serial:
		return _fail(&"reading_checkpoint_invalid")
	if saved.boundary != "control" and saved.position_id != tail.line_id:
		return _fail(&"reading_frontier_invalid")
	var progress := {"story_day": saved.story_day, "recovery_anchor": saved.recovery_anchor,
		"history_sections": saved.history_sections}
	if not TRAVERSAL.valid_player_progress(progress): return _fail(&"reading_checkpoint_invalid")
	if catalogue.is_empty():
		var configured := configure_scene()
		if not configured.ok: return configured
	var fallback: bool = saved.registration_sha256 != fingerprint and not _caption_variants_by_line.has(tail.line_id)
	var current: Dictionary = saved.duplicate()
	current.registration_sha256 = fingerprint
	if fallback:
		current.history_sections = saved.history_sections.duplicate()
		while not current.history_sections.is_empty():
			var anchor: String = current.history_sections.back().checkpoint_id
			if _caption_variants_by_line.has(anchor):
				current.entry_id = _caption_variants_by_line[anchor].owning_entry_id
				current.position_id = anchor
				current.history_sections[-1] = current.history_sections.back().merged({"last_line_id": anchor}, true)
				break
			current.history_sections.pop_back()
		if current.history_sections.is_empty():
			var opener: String = _scene_bundle.scene_programme.get("day_openers", {}).get(str(saved.story_day), "")
			if opener.is_empty():
				return _content_error("Missing opening for day %d" % saved.story_day,
					{"story_day": saved.story_day, "line_id": tail.line_id})
			var prepared := _ensure_scene_programme(opener)
			if not prepared.ok: return prepared
			var nodes: Array = _scene_programmes[opener].nodes
			if nodes.is_empty() or nodes[0].kind != "caption":
				return _content_error("Missing opening caption: " + opener, {"entry_id": opener})
			current.entry_id = opener
			current.position_id = nodes[0].line_id
			current.history_sections.append({"checkpoint_id": current.position_id, "last_line_id": current.position_id})
		current.boundary = "line"
		current.captions = [tail.merged({"line_id": current.position_id}, true)]
		current.recovery_anchor = {"entry_id": current.entry_id, "line_id": current.position_id}
	var days: Dictionary = _scene_bundle.scene_programme.get("story_days", {})
	current.story_day = maxi(int(saved.story_day), int(days.get(current.entry_id, saved.story_day)))
	if current.boundary == "control":
		var prepared: Dictionary = _ensure_scene_programme(current.entry_id)
		if not prepared.ok: return prepared
		var nodes: Array = _scene_programmes[current.entry_id].nodes
		var saved_line: String = current.captions[0].line_id
		if not _scene_programmes[current.entry_id].caption_nodes.has(saved_line):
			return _content_error("Missing dialogue ID: " + saved_line,
				{"entry_id": current.entry_id, "line_id": saved_line})
		for index: int in nodes.size():
			if nodes[index].kind != "control" or nodes[index].marker_id != current.position_id: continue
			var registered: Dictionary = _scene_tables.markers.get(current.position_id, {})
			if registered.get("entry_id") == current.entry_id and registered.marker.kind != "challenge.playable":
				current.boundary = "line"
				current.position_id = saved_line
				break
			var markers: Array = _scene_tables.entries[current.entry_id].markers
			var preceding: Dictionary = DialogicEntryManifest.runtime_adapter_script()._scene_control_authored_predecessor(index, {"nodes": nodes}, markers)
			if preceding.ok:
				current.captions = [tail.merged({"line_id": preceding.value.line_id}, true)]
				current.history_sections = saved.history_sections.duplicate()
				current.history_sections[-1] = current.history_sections.back().merged({"last_line_id": preceding.value.line_id}, true)
	if not restored_line or current.story_day != saved.story_day:
		var restored: Dictionary = restore_player(current, current.entry_id)
		if not restored.ok and current.boundary == "between_entries":
			current.boundary = "line"
			restored = restore_player(current, current.entry_id)
		if not restored.ok: return restored
	var result := {"entry_id": current.entry_id, "content_version": catalogue[current.entry_id].content_version,
		"manifest_fingerprint": fingerprint, "frozen_context": ledger.check_session_view(
			current.session_token, current.entry_id, current.occurrence_id).value, "reading_session": current,
		"stage": checkpoint.stage, "transaction_id": checkpoint.transaction_id}
	return {"ok": true, "value": {"checkpoint": result, "story_day": current.story_day, "fallback": fallback}}

static func expand_player_checkpoint(checkpoint: Dictionary) -> Dictionary:
	var expanded := expanded_checkpoint_view(checkpoint)
	if expanded.ok: READ_ONLY.freeze(expanded.value)
	return expanded

static func expanded_checkpoint_view(checkpoint: Dictionary) -> Dictionary:
	if checkpoint.get("stage") != "scene": return {"ok": true, "value": checkpoint}
	var reading: Variant = checkpoint.get("reading_session")
	if not reading is Dictionary or reading.get("schema_version") not in [5, 7]:
		return _fail(&"reading_checkpoint_invalid")
	if reading.schema_version == 5: return {"ok": true, "value": checkpoint}
	var session: RefCounted = load("res://scripts/narrative/SoloReadingSession.gd").new()
	var configured: Dictionary = session.configure_scene()
	if not configured.ok: return configured
	var restored: Dictionary = session.restore_player(reading, str(checkpoint.get("entry_id", "")))
	if not restored.ok and restored.get("code") == &"reading_content_error" \
			and reading.boundary in ["control", "between_entries"]:
		var normalized: Dictionary = session._normalize_player_checkpoint(checkpoint)
		if not normalized.ok: return normalized
		checkpoint = normalized.value.checkpoint
		reading = checkpoint.reading_session
	elif not restored.ok: return restored
	var frontier := {}
	if reading.boundary == "line":
		var tail: Dictionary = reading.captions.back()
		frontier = {"line_id": tail.line_id, "publication_id": tail.publication_id}
	var captured: Dictionary = session.capture_view(frontier)
	if not captured.ok: return captured
	return {"ok": true, "value": checkpoint.merged({"reading_session": captured.value}, true), "session": session}

func _project_player_reading(saved: Dictionary) -> Dictionary:
	var caption := {}
	for index: int in range(saved.ledger.captions.size() - 1, -1, -1):
		var row: Dictionary = saved.ledger.captions[index]
		if row.occurrence_id == saved.occurrence_id and row.beat.owning_entry_id == saved.entry_id:
			caption = {"line_id": row.beat.line_id, "publication_id": row.publication_id}
			break
	if caption.is_empty(): return _fail(&"reading_frontier_invalid")
	var position: String = caption.line_id
	if saved.boundary == "control":
		var nodes: Array = _scene_programmes[saved.entry_id].nodes
		if saved.program_index < 0 or saved.program_index >= nodes.size() or nodes[saved.program_index].kind != "control":
			return _content_error("Missing dialogue control in passage: " + saved.entry_id, {"entry_id": saved.entry_id})
		position = nodes[saved.program_index].marker_id
	var compact := {"schema_version": 7, "registration_sha256": fingerprint,
		"entry_id": saved.entry_id, "occurrence_id": saved.occurrence_id,
		"boundary": saved.boundary, "position_id": position,
		"session_token": saved.ledger.session_token,
		"publication_serial": _scene_publication_high_water(saved.ledger.captions), "captions": [caption]}
	var progress: Dictionary = saved.get("player_progress", {})
	if progress.is_empty():
		progress = {}
		TRAVERSAL.append_player_caption(progress, saved.entry_id, caption.line_id, _story_day(saved.entry_id))
	compact.merge(progress)
	return {"ok": true, "value": compact}

func restore_player(saved: Dictionary, entry_id: String) -> Dictionary:
	if not catalogue.has(entry_id):
		return _content_error("Missing passage: " + entry_id, {"entry_id": entry_id, "position_id": saved.get("position_id", "")})
	if family != "scene" or not FROZEN._exact(saved, PLAYER_READING_KEYS) \
			or typeof(saved.schema_version) != TYPE_INT or saved.schema_version != 7 \
			or saved.registration_sha256 != fingerprint or saved.entry_id != entry_id \
			or saved.boundary not in ["line", "control", "between_entries"] \
			or not saved.position_id is String or saved.position_id.is_empty() \
			or not saved.session_token is String or saved.session_token.strip_edges().is_empty() \
			or not saved.occurrence_id is String or saved.occurrence_id.strip_edges().is_empty() \
			or typeof(saved.publication_serial) != TYPE_INT or saved.publication_serial <= 0 \
			or saved.publication_serial == 9223372036854775807 \
			or not saved.captions is Array or saved.captions.size() != 1:
		return _fail(&"reading_checkpoint_invalid")
	var prepared := _ensure_scene_programme(entry_id)
	if not prepared.ok:
		if prepared.get("code") == &"reading_content_error":
			prepared.details["position_id"] = saved.position_id
			prepared.message += "\nSaved dialogue position: " + saved.position_id
		return prepared
	var progress := {"story_day": saved.story_day, "recovery_anchor": saved.recovery_anchor,
		"history_sections": saved.history_sections}
	if not TRAVERSAL.valid_player_progress(progress): return _fail(&"reading_checkpoint_invalid")
	var caption: Variant = saved.captions[0]
	if not caption is Dictionary or not FROZEN._exact(caption, ["line_id", "publication_id"]) \
			or not caption.line_id is String or not caption.publication_id is String \
			or caption.publication_id != "caption:%d" % saved.publication_serial:
		return _fail(&"reading_frontier_invalid")
	if not _caption_variants_by_line.has(caption.line_id):
		return _content_error("Missing dialogue ID: " + caption.line_id, {"entry_id": entry_id, "line_id": caption.line_id})
	var beat: Dictionary = _caption_variants_by_line[caption.line_id]
	if beat.owning_entry_id != entry_id:
		return _content_error("Dialogue ID is not in this passage: " + caption.line_id,
			{"entry_id": entry_id, "line_id": caption.line_id})
	var programme: Dictionary = _scene_programmes[entry_id]
	var nodes: Array = programme.nodes
	var positions: Dictionary = programme.control_nodes if saved.boundary == "control" else programme.caption_nodes
	var position: Variant = positions.get(saved.position_id, -1)
	if position == null:
		return _content_error("Ambiguous dialogue position: " + saved.position_id,
			{"entry_id": entry_id, "position_id": saved.position_id})
	var index: int = position
	if index < 0:
		return _content_error("Missing dialogue position: " + saved.position_id, {"entry_id": entry_id, "position_id": saved.position_id})
	if saved.boundary == "control":
		var markers: Array = _scene_tables.entries[entry_id].markers
		var predecessor: Dictionary = DialogicEntryManifest.runtime_adapter_script()._scene_control_authored_predecessor(index, {"nodes": nodes}, markers)
		if not predecessor.ok or predecessor.value.line_id != caption.line_id:
			return _content_error("Cannot restore held dialogue control: " + saved.position_id,
				{"entry_id": entry_id, "position_id": saved.position_id, "line_id": caption.line_id})
	else:
		if caption.line_id != saved.position_id: return _fail(&"reading_frontier_invalid")
		if saved.boundary == "between_entries":
			index = nodes[index].next
			var visited := {}
			while index >= 0 and index < nodes.size() and nodes[index].kind == "jump" and not visited.has(index):
				visited[index] = true
				index = nodes[index].next
			if index < 0 or index >= nodes.size() or nodes[index].kind != "completion":
				return _content_error("Dialogue no longer ends at: " + saved.position_id,
					{"entry_id": entry_id, "position_id": saved.position_id})
	var frame := FROZEN.build_scene_frame(entry_id, saved.occurrence_id)
	if not frame.ok: return frame
	var live := {"schema_version": 5, "registration_sha256": fingerprint, "entry_id": entry_id,
		"occurrence_id": saved.occurrence_id, "program_index": index, "boundary": saved.boundary,
		"ledger": {"schema_version": 2, "session_token": saved.session_token,
			"frozen_context": {"family": "scene", "session_token": saved.session_token, "registration_sha256": fingerprint},
			"entry_contexts": {LEDGER.scene_frame_key(saved.occurrence_id, entry_id): frame.value}, "captions": [
				{"publication_id": caption.publication_id, "occurrence_id": saved.occurrence_id, "beat": beat}]},
		"frontier": caption if saved.boundary == "line" else {},
		"next_operation": null}
	if saved.is_read_only(): progress.make_read_only()
	live["player_progress"] = progress
	return restore(live, entry_id)

static func _scene_publication_high_water(captions: Array) -> int:
	var result := 0
	for row: Dictionary in captions:
		result = maxi(result, _scene_publication_serial(row.publication_id))
	return result

static func _scene_publication_serial(publication: String) -> int:
	var serial := publication.trim_prefix("caption:")
	return int(serial) if serial != publication and serial.is_valid_int() else 0

func _validate_scene_base(saved: Dictionary, entry_id: String) -> Dictionary:
	if not TRAVERSAL.valid_scene_reading_shape(saved): return _fail(&"reading_checkpoint_invalid")
	return _check_scene_position(saved, entry_id)

func _check_scene_position(saved: Dictionary, entry_id: String) -> Dictionary:
	if saved.entry_id != entry_id or saved.registration_sha256 != fingerprint or not catalogue.has(entry_id):
		return _fail(&"reading_checkpoint_invalid")
	var prepared := _ensure_scene_programme(entry_id)
	if not prepared.ok: return prepared
	var nodes: Array = _scene_programmes[entry_id].nodes
	if saved.program_index >= nodes.size(): return _fail(&"reading_frontier_invalid")
	var node: Dictionary = nodes[saved.program_index]
	var expected_kind: String = "line" if node.kind == "caption" else ("between_entries" if node.kind == "completion" else node.kind)
	if saved.boundary != expected_kind: return _fail(&"reading_frontier_invalid")
	if saved.boundary == "line" and node.line_id != saved.frontier.line_id: return _fail(&"reading_frontier_invalid")
	var retained: Dictionary = saved.ledger
	if not TRAVERSAL._same(retained.frozen_context, {"family": "scene", "session_token": retained.session_token,
			"registration_sha256": fingerprint}): return _fail(&"reading_context_invalid")
	return {"ok": true}

func _validate_scene_saved(saved: Dictionary, entry_id: String) -> Dictionary:
	var checked := _validate_scene_base(saved, entry_id)
	if not checked.ok: return checked
	if saved.next_operation == null: return checked
	var operation := TRAVERSAL.validated_scene_opposite_view(saved, entry_id, _scene_programmes[entry_id].nodes)
	if not operation.ok: return operation
	var endpoint := _validate_scene_base(operation.value, entry_id)
	if not endpoint.ok: return endpoint
	return checked

func caption_precedes_control() -> bool:
	if boundary != "line" or not _scene_programmes.has(latest_entry): return false
	var nodes: Array = _scene_programmes[latest_entry].nodes
	if scene_index < 0 or scene_index >= nodes.size(): return false
	var node: Dictionary = nodes[scene_index]
	return node.kind == "caption" and nodes[node.next].kind == "control"

func scene_control_continuation_view(candidate: NarrativeCaptionLedger = null) -> Dictionary:
	if family != "scene" or boundary != "control": return _fail(&"reading_next_unavailable")
	var source := _capture_scene({})
	if not source.ok: return source
	var nodes: Array = _scene_programmes[latest_entry].nodes
	var node: Dictionary = nodes[scene_index]
	var target: int = scene_index + 1
	if node.kind != "control" or target >= nodes.size() or nodes[target].kind != "caption": return _content_error("Cannot continue dialogue in: " + latest_entry, {"entry_id": latest_entry, "program_index": scene_index})
	var reading: Dictionary = source.value
	READ_ONLY.freeze(reading)
	if candidate == null: candidate = ledger.fork_live()
	if not _caption_variants_by_line.has(nodes[target].line_id):
		return _content_error("Unregistered dialogue ID: " + nodes[target].line_id,
			{"entry_id": latest_entry, "line_id": nodes[target].line_id})
	var beat: Dictionary = _caption_variants_by_line[nodes[target].line_id]
	var allocation := candidate.allocate_publication(command_id, latest_entry, scene_occurrence)
	if not allocation.ok: return allocation
	var published := candidate.publish_caption(command_id, allocation.value, beat, scene_occurrence)
	if not published.ok: return published
	var plan := {"schema_version": 3, "entry_id": latest_entry, "source_reading": reading,
		"major_checkpoint": _is_major_marker(node.marker_id),
		"path": [{"from": scene_index, "to": target}], "traversed_captions": [],
		"destination": {"kind": "line", "program_index": target, "caption": {
			"publication_id": allocation.value, "occurrence_id": scene_occurrence, "beat": beat}}}
	if nodes[target].has("self_talk"): plan["paired_lines"] = {nodes[target].line_id: nodes[target].self_talk.line_id}
	return {"ok": true, "value": plan}

func prepare_scene_next(frontier: Dictionary, is_witnessed: Callable, candidate: NarrativeCaptionLedger = null) -> Dictionary:
	if family != "scene" or boundary != "line" or not is_witnessed.is_valid(): return _fail(&"reading_next_unavailable")
	if ledger == null or not ledger.is_current_occurrence(command_id, latest_entry, frontier, scene_occurrence):
		return _fail(&"reading_next_source_invalid")
	var source := _capture_scene(frontier)
	if not source.ok: return source
	var reading: Dictionary = source.value
	READ_ONLY.freeze(reading)
	if candidate == null: candidate = ledger.fork_live()
	var nodes: Array = _scene_programmes[latest_entry].nodes
	if nodes[scene_index].kind != "caption" or nodes[scene_index].line_id != frontier.line_id:
		return _fail(&"reading_next_source_invalid")
	var index: int = scene_index
	var path: Array = []
	var captions: Array = []
	var pairs := {}
	var destination := {}
	var visited := {}
	while destination.is_empty():
		if visited.has(index): return _content_error("Cannot continue dialogue in: " + latest_entry, {"entry_id": latest_entry, "program_index": scene_index})
		visited[index] = true
		var node: Dictionary = nodes[index]
		if node.kind not in ["caption", "jump"]: return _content_error("Cannot continue dialogue in: " + latest_entry, {"entry_id": latest_entry, "program_index": scene_index})
		var target: int = node.next
		path.append({"from": index, "to": target})
		var next: Dictionary = nodes[target]
		var backward: bool = node.kind == "jump" and target <= index
		if next.kind == "caption":
			if not _caption_variants_by_line.has(next.line_id):
				return _content_error("Unregistered dialogue ID: " + next.line_id,
					{"entry_id": latest_entry, "line_id": next.line_id})
			var beat: Dictionary = _caption_variants_by_line[next.line_id]
			var witnessed: Variant = is_witnessed.call(beat)
			if typeof(witnessed) != TYPE_BOOL: return _fail(&"reading_next_witness_invalid")
			if next.has("self_talk"):
				pairs[next.line_id] = next.self_talk.line_id
				var thought_witnessed: Variant = is_witnessed.call(_caption_variants_by_line[next.self_talk.line_id])
				if typeof(thought_witnessed) != TYPE_BOOL: return _fail(&"reading_next_witness_invalid")
				witnessed = witnessed and thought_witnessed
			var allocation := candidate.allocate_publication(command_id, latest_entry, scene_occurrence)
			if not allocation.ok: return allocation
			var publication := candidate.publish_caption(command_id, allocation.value, beat, scene_occurrence)
			if not publication.ok: return publication
			var row := {"publication_id": allocation.value, "occurrence_id": scene_occurrence, "beat": beat}
			if backward or not witnessed: destination = {"kind": "line", "program_index": target, "caption": row}
			else: captions.append(row)
		elif next.kind in ["control", "completion"]:
			destination = {"kind": next.kind, "program_index": target, "caption": null}
		elif backward: return _content_error("Cannot continue dialogue in: " + latest_entry, {"entry_id": latest_entry, "program_index": scene_index})
		index = target
	var plan := {"schema_version": 3, "entry_id": latest_entry, "source_reading": reading,
		"path": path, "traversed_captions": captions, "destination": destination}
	if not pairs.is_empty(): plan["paired_lines"] = pairs
	return {"ok": true, "value": plan}

func project_scene_day_history(frontier: Dictionary) -> Dictionary:
	if family != "scene": return _fail(&"reading_session_unavailable")
	if ledger == null or ledger._sequence.is_empty(): return _fail(&"reading_frontier_invalid")
	var tail: Dictionary = ledger._sequence.back()
	if tail.occurrence_id != scene_occurrence or tail.beat.owning_entry_id != latest_entry:
		return _fail(&"reading_frontier_invalid")
	var projected: Dictionary = HISTORY.project_blocks(
		player_progress.get("history_sections", []), _caption_variants_by_line, _scene_tables, _history_programme)
	if not projected.ok: return projected
	var rows: Array = projected.value.captions
	var thought: Dictionary = _scene_programmes[latest_entry].thoughts.get(tail.beat.line_id, {})
	var expected_tail: String = tail.beat.line_id
	if not thought.is_empty() and rows.any(func(row: Dictionary) -> bool: return row.line_id == thought.line_id):
		expected_tail = thought.line_id
	if rows.is_empty() or rows.back().line_id != expected_tail or rows.back().entry_id != latest_entry:
		return _fail(&"reading_frontier_invalid")
	for row: Dictionary in rows:
		if row.line_id == tail.beat.line_id: row.publication_id = tail.publication_id
	frontier.make_read_only()
	return {"ok": true, "value": {"captions": rows, "frontier": frontier,
		"session_id": command_id, "occurrence_id": scene_occurrence}}

func _history_programme(entry_id: String) -> Dictionary:
	var prepared := _ensure_scene_programme(entry_id)
	if not prepared.ok: return prepared
	return {"ok": true, "value": _scene_programmes[entry_id]}

func scene_pair_beats(line_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _caption_variants_by_line.has(line_id): return result
	var beat: Dictionary = _caption_variants_by_line[line_id]
	result.append(beat)
	var thought: Dictionary = _scene_programmes.get(beat.owning_entry_id, {}).get("thoughts", {}).get(line_id, {})
	if not thought.is_empty(): result.append(_caption_variants_by_line[thought.line_id])
	return result

func project_self_talk(frontier: Dictionary) -> Dictionary:
	var updated := _update_scene_progress()
	if not updated.ok: return updated
	var rows: Array[Dictionary] = []
	var thought: Dictionary = _scene_programmes.get(latest_entry, {}).get("thoughts", {}).get(frontier.get("line_id", ""), {})
	if not thought.is_empty():
		var encountered: bool = player_progress.get("history_sections", []).any(
			func(section: Dictionary) -> bool: return thought.line_id == section.last_line_id)
		if encountered: rows.append({"id": thought.line_id, "text": thought.text})
		else: thought = {}
	return {"ok": true, "value": {"rows": rows, "live_start": 0,
		"current_thought": thought.get("text", ""), "current_thought_id": thought.get("line_id", "")}}

func completed(entry_id: String) -> void:
	if latest_entry == entry_id:
		if not next_operation.is_empty() and (next_operation.phase != "destination" \
				or next_operation.plan.destination.kind != "completion"):
			next_operation = {}
		boundary = "between_entries"

func current_caption_variant_view(entry_id: String, frontier: Dictionary) -> Dictionary:
	if ledger == null or boundary != "line" or latest_entry != entry_id \
			or not ledger.is_current_occurrence(command_id, entry_id, frontier, scene_occurrence if family == "scene" else ""):
		return _fail(&"reading_frontier_unavailable")
	var beat: Dictionary = _caption_variants_by_line.get(frontier.line_id, {})
	if beat.is_empty() or beat.owning_entry_id != entry_id: return _fail(&"reading_frontier_unavailable")
	return {"ok": true, "value": beat}

func capture(frontier: Dictionary) -> Dictionary:
	var checked := capture_view(frontier)
	if checked.ok: READ_ONLY.freeze(checked.value)
	return checked

func capture_view(frontier: Dictionary) -> Dictionary:
	return _capture_scene(frontier, null if next_operation.is_empty() else next_operation)

func validate_saved(saved: Dictionary, entry_id: String) -> Dictionary:
	return _validate_scene_saved(saved, entry_id)

func validate_scene_event_anchors(anchors: Array[Dictionary]) -> Dictionary:
	for anchor: Dictionary in anchors:
		var shape := validate_scene_anchor_shape(anchor)
		if not shape.ok: return shape
		if family != "scene" or ledger == null: return _scene_anchor_failure(&"event_anchor_invalid")
		if anchor.catalogue_fingerprint != fingerprint or not catalogue.has(anchor.entry_id) \
				or catalogue[anchor.entry_id].content_version != anchor.content_version:
			return _scene_anchor_failure(&"event_anchor_catalogue_mismatch")
		var frontier := {"line_id": anchor.line_id, "publication_id": anchor.publication_id}
		if not ledger.is_current_occurrence(command_id, anchor.entry_id, frontier, anchor.session_id):
			return _scene_anchor_failure(&"event_anchor_invalid")
	return {"ok": true}

static func validate_scene_anchor_shape(anchor: Dictionary) -> Dictionary:
	var keys := ["session_id", "entry_id", "content_version", "catalogue_fingerprint", "publication_id", "line_id"]
	if anchor.size() != keys.size(): return _scene_anchor_failure(&"event_anchor_invalid")
	for key: String in keys:
		if not anchor.has(key): return _scene_anchor_failure(&"event_anchor_invalid")
	if typeof(anchor.get("content_version")) != TYPE_INT or anchor.content_version <= 0:
		return _scene_anchor_failure(&"event_anchor_invalid")
	for key: String in ["session_id", "entry_id", "catalogue_fingerprint", "publication_id", "line_id"]:
		if typeof(anchor[key]) != TYPE_STRING or anchor[key].strip_edges().is_empty(): return _scene_anchor_failure(&"event_anchor_invalid")
	return {"ok": true}

static func _scene_anchor_failure(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "details": {}, "receipt": {}}

func restore(saved: Dictionary, entry_id: String) -> Dictionary:
	var scene_checked := _validate_scene_saved(saved, entry_id)
	if not scene_checked.ok: return scene_checked
	var retained: Dictionary = saved.ledger
	var candidate := LEDGER.new()
	var restored := candidate.restore_scene_snapshot(retained.session_token, retained.frozen_context, retained, retained.entry_contexts, _scene_registration)
	if not restored.ok: return restored
	ledger = candidate
	command_id = saved.ledger.session_token
	latest_entry = entry_id
	scene_occurrence = saved.occurrence_id
	scene_index = saved.program_index
	boundary = saved.boundary
	next_operation = saved.next_operation if saved.next_operation is Dictionary else {}
	READ_ONLY.freeze(next_operation)
	player_progress = saved.get("player_progress", {})
	READ_ONLY.freeze(player_progress)
	_pending_checkpoint = player_progress.is_empty()
	_progress_publication = _scene_publication_high_water(saved.ledger.captions) if not player_progress.is_empty() else 0
	return {"ok": true}

func prepare_next(frontier: Dictionary, is_witnessed: Callable) -> Dictionary:
	return prepare_scene_next(frontier, is_witnessed)

func project(frontier: Dictionary) -> Dictionary:
	return project_scene_day_history(frontier)

func entry_program(entry_id: String, context: Dictionary = {}) -> Dictionary:
	if not catalogue.has(entry_id): return _fail(&"reading_entry_unavailable")
	if not context.is_empty() and not LEDGER.valid_scene_frame(context, str(context.get("playback_id", "")), entry_id): return _fail(&"reading_context_invalid")
	var programme: Dictionary = catalogue[entry_id]
	var lines: Array = programme.lines
	var texts: Dictionary = _scene_programmes.get(entry_id, {}).get("text_by_line", {})
	for index: int in lines.size():
		var line: Dictionary = lines[index]
		if texts.has(line.line_id) and texts[line.line_id] != line.get("text"):
			if is_same(lines, programme.lines): lines = lines.duplicate()
			lines[index] = line.merged({"text": texts[line.line_id]}, true)
	if not is_same(lines, programme.lines): programme = programme.merged({"lines": lines}, true)
	return {"ok": true, "value": programme}

static func _content_error(message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": &"reading_content_error", "message": message, "details": details}

static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "message": ""}
