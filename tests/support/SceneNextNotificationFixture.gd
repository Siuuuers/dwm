extends RefCounted
## Non-canon authored marker programme; production startup never registers it.
const BASE := preload("res://tests/support/ReadingNextFixture.gd")
const ENTRY := BASE.ENTRY
const FIRST := "fixture.next.a"
const SECOND := "fixture.next.b"
const EVENT := "fixture.notice.set"
const PATH := "res://tests/fixtures/dialogic/scene_next_notification.dtl"

class MarkerSession extends "res://tests/support/retained/CalendarReadingSession.gd":
	func install_marker(document: Dictionary) -> void:
		marker_fingerprint = str(JSON_WRITER.stringify(document).value).sha256_text()
		for row: Dictionary in document.entries: marker_entries[row.entry_id] = row.marker
		FROZEN._freeze(marker_entries)

	func prepare_marker_next(frontier: Dictionary, is_witnessed: Callable, semantic: Dictionary = {}) -> Dictionary:
		if not marker_entries.has(latest_entry) or not is_witnessed.is_valid() \
				or boundary not in ["line", "notification"]: return _fail(&"reading_next_unavailable")
		var captured := capture(frontier)
		if not captured.ok: return captured
		var source: Dictionary = captured.value.merged({"next_operation": null}, true)
		var marker: Dictionary = marker_entries[latest_entry]
		var lines: Array = catalogue[latest_entry].lines
		var tail: Dictionary = source.ledger.captions.back()
		var index := -1
		for ordinal: int in lines.size():
			if lines[ordinal].line_id == tail.beat.line_id: index = ordinal
		if index < 0: return _fail(&"reading_frontier_invalid")
		var candidate := (ledger as CALENDAR_LEDGER).fork_legacy_checkpoint()
		var traversed: Array = []
		var destination := {"kind": "completion"}
		var crossed := _marker_crossed(source, latest_entry)
		for ordinal: int in range(index, lines.size()):
			if not crossed and lines[ordinal].line_id == marker.after_line_id:
				if semantic.is_empty(): return {"ok": true, "needs_event": true}
				var anchor_frontier := candidate.latest_frontier()
				destination = {"kind": "notification", "semantic": semantic.duplicate(true), "anchor": {
					"session_id": command_id, "entry_id": latest_entry, "content_version": catalogue[latest_entry].content_version,
					"catalogue_fingerprint": fingerprint, "line_id": anchor_frontier.line_id, "publication_id": anchor_frontier.publication_id}}
				break
			if ordinal + 1 >= lines.size(): break
			var variant: Dictionary = _caption_variants_by_line[lines[ordinal + 1].line_id]
			var witnessed: Variant = is_witnessed.call(variant)
			if typeof(witnessed) != TYPE_BOOL: return _fail(&"reading_next_witness_invalid")
			var allocation := candidate.allocate_publication(command_id, latest_entry)
			if not allocation.ok: return allocation
			var published := candidate.publish_caption(command_id, allocation.value, variant)
			if not published.ok: return published
			var row := {"publication_id": allocation.value, "beat": variant.duplicate(true)}
			if not witnessed:
				destination = {"kind": "line", "caption": row}
				break
			traversed.append(row)
		var plan := {"schema_version": 2, "entry_id": latest_entry, "source_reading": source,
			"traversed_captions": traversed, "destination": destination}
		var checked := SAVED_OPERATION.encode_plan(plan, 2)
		if not checked.ok: return checked
		var route := _validate_marker_route(plan, SAVED_OPERATION._marker_projection_view(plan, "destination"))
		return {"ok": true, "value": plan} if route.ok else route

static func catalogue() -> Dictionary:
	return {"kind": "solo_reading_catalogue", "schema_version": 1, "entries": [
		{"entry_id": ENTRY, "content_version": 1, "lines": [
			{"beat_id": "fixture.next.beat.a", "line_id": FIRST, "text": "FIRST — a deliberately long partial reveal that remains visible until one Next activation finishes it and commits the registered notification without publishing SECOND.", "revision": "fixture-v1"},
			{"beat_id": "fixture.next.beat.b", "line_id": SECOND, "text": "SECOND — visible only after the next deliberate activation.", "revision": "fixture-v1"}]},
		{"entry_id": "dating.solo.priscilla.day1.post_challenge", "content_version": 1, "lines": [
			{"beat_id": "fixture.next.post", "line_id": "fixture.next.post", "text": "POST", "revision": "fixture-v1"}]}]}

static func markers(fingerprint: String) -> Dictionary:
	return {"kind": "reading_notification_markers", "schema_version": 1, "entries": [
		{"entry_id": ENTRY, "content_version": 1, "catalogue_fingerprint": fingerprint, "marker": {
			"event_id": EVENT, "ordinal": 0, "predecessor": "", "kind": "notification.set",
			"payload": {"notification_id": "fixture.notice", "content_id": "fixture.notice.text", "parameters": {}},
			"after_line_id": FIRST, "before_line_id": SECOND, "label": "scene.marker." + EVENT}}]}

static func configured(document: Dictionary = {}) -> RefCounted:
	var session := MarkerSession.new()
	var result: Dictionary = session.configure(catalogue() if document.is_empty() else document)
	if not result.ok: return null
	session.install_marker(markers(session.fingerprint))
	return session

static func started(publish: bool = true) -> RefCounted:
	var session: RefCounted = configured()
	if session == null: return null
	var seed := BASE.snapshot()
	var reading: Dictionary = seed.narrative_checkpoint.reading_session
	if not session.begin(reading.ledger.session_token, ENTRY).ok: return null
	if not session.admit(ENTRY, seed.narrative_checkpoint.frozen_context).ok: return null
	if publish:
		var allocation: Dictionary = session.ledger.allocate_publication(session.command_id, ENTRY)
		if not allocation.ok: return null
		if not session.ledger.publish_line(session.command_id, allocation.value, ENTRY, FIRST).ok: return null
	return session

static func frontier(session: RefCounted) -> Dictionary:
	var tail: Dictionary = session.ledger.snapshot().captions.back()
	return {"line_id": tail.beat.line_id, "publication_id": tail.publication_id}

static func semantic(session: RefCounted) -> Dictionary:
	var seed := BASE.snapshot()
	return {"schema_version": 1, "source": {"run_id": seed.run_id,
		"branch_id": seed.lifecycle.branch_id, "causal_day_instance": "fixture.day.1",
		"scene_occurrence": session.command_id, "entry_id": ENTRY, "content_version": 1},
		"event_id": EVENT, "ordinal": 0, "predecessor": "", "kind": "notification.set",
		"payload": {"notification_id": "fixture.notice", "content_id": "fixture.notice.text", "parameters": {}},
		"command_id": "fixture.marker.command", "issuer_receipt": {"token": "fixture.marker.command"}}
