extends RefCounted

const CURRENT := preload("res://scripts/narrative/FrozenRunContext.gd")
const FROZEN := preload("res://scripts/narrative/FrozenPresentationContext.gd")
const CAPTION_REGISTRY := preload("res://scripts/narrative/NarrativeCaptionRegistry.gd")
const READING_NEXT := preload("res://scripts/narrative/ReadingTraversalOperation.gd")
const SCHEDULE_SCHEMA := preload("res://scripts/domain/schedule/ScheduleStateSchema.gd")
const CONTACT_STATE := preload("res://scripts/domain/contact/ContactInvitationState.gd")
const HOSPITAL := preload("res://scripts/narrative/HospitalFrozenContext.gd")
const DATING_KEY := "dating_frozen_contexts_v1"
const HOSPITAL_KEY := "hospital_frozen_contexts_v1"

static func _is_scene_checkpoint(checkpoint: Variant) -> bool:
	if not checkpoint is Dictionary: return false
	var reading: Variant = checkpoint.get("reading_session")
	var frame: Variant = checkpoint.get("frozen_context")
	return (reading is Dictionary and ((typeof(reading.get("schema_version")) == TYPE_INT and reading.schema_version == 5) \
			or reading.has("registration_sha256") or reading.has("occurrence_id"))) \
			or (frame is Dictionary and (frame.get("role") is String and frame.role == "scene"))

static func validate_reading_checkpoint(checkpoint: Dictionary, snapshot: Dictionary) -> Dictionary:
	if not _exact(checkpoint, ["content_version", "entry_id", "frozen_context", "manifest_fingerprint",
			"stage", "transaction_id", "reading_session"]) \
			or typeof(checkpoint.get("content_version")) != TYPE_INT or checkpoint.content_version <= 0 \
			or not checkpoint.get("frozen_context") is Dictionary:
		return _fail(&"reading_session_invalid")
	for key: String in ["entry_id", "manifest_fingerprint", "stage", "transaction_id"]:
		if not FROZEN._field(checkpoint[key], "id"): return _fail(&"reading_session_invalid")
	if _is_scene_checkpoint(checkpoint): return CURRENT.validate(snapshot)

	if not snapshot.get("lifecycle") is Dictionary or not snapshot.get("gameplay") is Dictionary \
			or not snapshot.get("contacts") is Dictionary \
			or not snapshot.gameplay.get("route_context") is Dictionary:
		return _saved_run_failure(snapshot, "saved_owner_sections")
	var reading: Variant = checkpoint.get("reading_session")
	if reading is Dictionary and typeof(reading.get("schema_version")) == TYPE_INT and reading.schema_version == 3:
		if snapshot.get("route_id") != "hospital": return _saved_run_failure(snapshot, "hospital_route")
		if not _exact(reading, ["schema_version", "family", "catalogue_fingerprint", "boundary", "ledger", "frontier"]) \
				or reading.family != "hospital" or not FROZEN._field(reading.catalogue_fingerprint, "id") \
				or reading.boundary not in ["line", "between_entries"] or not reading.frontier is Dictionary \
				or not _valid_reading_ledger(reading.ledger):
			return _fail(&"reading_session_invalid")
		return _hospital_reading(checkpoint, snapshot, reading)
	if snapshot.get("route_id") != "dating": return _saved_run_failure(snapshot, "dating_route")
	if reading is Dictionary and typeof(reading.get("schema_version")) == TYPE_INT \
			and reading.schema_version == 4:
		if not READING_NEXT.valid_marker_reading_shape(reading): return _fail(&"reading_session_invalid")
		if reading.next_operation != null:
			var operation := READING_NEXT.validated_operation_view(reading, checkpoint.entry_id)
			if not operation.ok: return operation
		if reading.ledger.captions.back().beat.owning_entry_id != checkpoint.entry_id:
			return _fail(&"reading_physical_owner_mismatch")
		var frontier: Dictionary = reading.frontier
		var boundary: String = reading.boundary
		if boundary == "notification":
			var anchor: Dictionary = frontier.anchor
			if anchor.entry_id != checkpoint.entry_id or anchor.content_version != checkpoint.content_version:
				return _fail(&"reading_physical_owner_mismatch")
			frontier = {"line_id": anchor.line_id, "publication_id": anchor.publication_id}
			boundary = "line"
		reading = {"schema_version": 1, "catalogue_fingerprint": reading.catalogue_fingerprint,
			"boundary": boundary, "ledger": reading.ledger, "frontier": frontier}
	if reading is Dictionary and typeof(reading.get("schema_version")) == TYPE_INT \
			and reading.schema_version == 2:
		var operation := READING_NEXT.validated_operation_view(reading, checkpoint.entry_id)
		if not operation.ok: return operation
		reading = READING_NEXT.without_operation_view(reading)
	if not reading is Dictionary or not _exact(reading, ["schema_version", "catalogue_fingerprint", "boundary", "ledger", "frontier"]) \
			or typeof(reading.schema_version) != TYPE_INT or reading.schema_version != 1 \
			or not FROZEN._field(reading.catalogue_fingerprint, "id") \
			or reading.boundary not in ["line", "between_entries"] or not reading.frontier is Dictionary:
		return _fail(&"reading_session_invalid")
	var ledger: Variant = reading.ledger
	if not _valid_reading_ledger(ledger) or not _exact(ledger.frozen_context, ["completion_transaction_id", "pre_entry_id"]):
		return _fail(&"reading_session_invalid")
	var route: Dictionary = snapshot.gameplay.route_context
	var record: Variant = route.get("active_dating_challenge")
	if not record is Dictionary or record.get("host") != "canonical_solo" \
			or not FROZEN._field(record.get("completion_transaction_id"), "id") \
			or not FROZEN._field(record.get("physical_token"), "id"):
		return _fail(&"reading_physical_owner_mismatch")
	var dating := _dating(route, snapshot.lifecycle, snapshot.contacts, true)
	if not dating.ok: return dating
	var pre_entry := _dating_entry(record.context, "pre_challenge")
	var post_entry := _dating_entry(record.context, "post_challenge")
	if ledger.session_token != record.completion_transaction_id \
			or ledger.frozen_context != {"completion_transaction_id": record.completion_transaction_id, "pre_entry_id": pre_entry}:
		return _fail(&"reading_physical_owner_mismatch")
	var retained: Dictionary = route[DATING_KEY].entries
	var admitted := {}
	for entry: Variant in ledger.entry_contexts:
		if entry not in [pre_entry, post_entry] or not ledger.entry_contexts[entry] is Dictionary \
				or not retained.has(entry):
			return _fail(&"reading_entry_context_mismatch")
		var phase := "pre_challenge" if entry == pre_entry else "post_challenge"
		var expected := {"expected_stage": phase, "playback_id": str(record.physical_token) + ":" + phase,
			"role": "dating_phase", "transaction_id": str(record.completion_transaction_id) + ":" + phase,
			"presentation": retained[entry]}
		if ledger.entry_contexts[entry] != expected:
			return _fail(&"reading_entry_context_mismatch")
		admitted[entry] = expected.duplicate(true)
	if not admitted.has(pre_entry) or not admitted.has(checkpoint.get("entry_id")) \
			or checkpoint.get("frozen_context") != admitted.get(checkpoint.get("entry_id")) \
			or checkpoint.get("stage") != admitted[checkpoint.entry_id].expected_stage \
			or checkpoint.get("transaction_id") != admitted[checkpoint.entry_id].transaction_id \
			or (admitted.has(post_entry) and checkpoint.entry_id != post_entry):
		return _fail(&"reading_entry_context_mismatch")
	if reading.boundary == "line":
		if not _valid_line_frontier(reading.frontier): return _fail(&"reading_session_invalid")
		if record.phase != checkpoint.stage:
			return _fail(&"reading_physical_boundary_mismatch")
	elif not reading.frontier.is_empty() \
			or (checkpoint.entry_id == post_entry and record.phase not in ["post_challenge", "completed"]) \
			or (checkpoint.entry_id == pre_entry and record.phase == "completed"):
		return _fail(&"reading_physical_boundary_mismatch")
	var post_seen := false
	var publications := {}
	for row: Variant in ledger.captions:
		if not _admit_reading_caption(row, publications):
			return _fail(&"reading_caption_sequence_invalid")
		var entry: Variant = row.beat.get("owning_entry_id")
		if not admitted.has(entry) or (post_seen and entry == pre_entry):
			return _fail(&"reading_caption_sequence_invalid")
		post_seen = post_seen or entry == post_entry
	return {"ok": true, "value": {"entry_contexts": admitted}}

static func _valid_reading_ledger(ledger: Variant) -> bool:
	return ledger is Dictionary and _exact(ledger, ["session_token", "frozen_context", "entry_contexts", "captions"]) \
		and FROZEN._field(ledger.session_token, "id") and ledger.frozen_context is Dictionary \
		and ledger.entry_contexts is Dictionary and ledger.captions is Array

static func _valid_line_frontier(frontier: Dictionary) -> bool:
	return _exact(frontier, ["line_id", "publication_id"]) and FROZEN._field(frontier.line_id, "id") \
		and FROZEN._field(frontier.publication_id, "id")

static func _admit_reading_caption(row: Variant, publications: Dictionary) -> bool:
	if not row is Dictionary or not _exact(row, ["publication_id", "beat"]) \
			or not FROZEN._field(row.publication_id, "id") or not CAPTION_REGISTRY.valid_beat(row.beat) \
			or publications.has(row.publication_id): return false
	publications[row.publication_id] = true
	return true

static func _hospital_reading(checkpoint: Dictionary, snapshot: Dictionary, reading: Dictionary) -> Dictionary:
	var ledger: Dictionary = reading.ledger
	var lifecycle: Dictionary = snapshot.lifecycle
	var plan: Variant = lifecycle.get("active_resolution_plan")
	if not plan is Dictionary or not plan.get("stages") is Array \
			or not plan.get("committed_schedule") is Dictionary or not plan.committed_schedule.get("entries") is Array \
			or not FROZEN._field(plan.get("resolution_id"), "id") or not plan.get("resolution_issuer_receipt") is Dictionary \
			or typeof(plan.get("source_day")) != TYPE_INT or plan.source_day not in range(1, 8) \
			or typeof(lifecycle.get("day")) != TYPE_INT or lifecycle.day not in range(1, 8) \
			or lifecycle.get("state") != "PLAYING" or lifecycle.get("active_condition_hospital_plan") != null \
			or typeof(snapshot.gameplay.get("pending_hospital")) != TYPE_BOOL \
			or plan.source_day == 7 \
			or (plan.source_day != lifecycle.day and (plan.source_day != lifecycle.day - 1 \
				or _stage(plan, "increment_day").get("state") != "completed")):
		return _fail(&"reading_physical_owner_mismatch")
	var stage := {}
	for row: Variant in plan.stages:
		if not row is Dictionary: return _fail(&"reading_physical_owner_mismatch")
		if row.get("stage_id") == "hospital_if_triggered":
			if not stage.is_empty(): return _fail(&"reading_physical_owner_mismatch")
			stage = row
	for entry: Variant in plan.committed_schedule.entries:
		if not entry is Dictionary: return _fail(&"reading_physical_owner_mismatch")
	var sources := _contact_sources(snapshot.contacts, true)
	if not sources.ok: return sources
	var route: Dictionary = snapshot.gameplay.route_context
	var hospital := _hospital(route, {"active_resolution_plan": plan}, snapshot.contacts, snapshot.gameplay, true)
	if not hospital.ok: return hospital
	var request: Variant = route.get(HOSPITAL_KEY, {}).get("requests", {}).get(plan.get("resolution_id"))
	if not request is Dictionary or request.context.presentation.fields.qualifying_cause != "schedule_done":
		return _fail(&"reading_physical_owner_mismatch")
	var hashed := SCHEDULE_SCHEMA.canonical_sha256(request)
	if not hashed.ok: return _fail(&"reading_physical_owner_mismatch")
	var command_hash: String = hashed.value.sha256
	var token := HospitalFrozenContext.derive_token(request.completion_transaction_id, command_hash)
	if token.is_empty(): return _fail(&"reading_physical_owner_mismatch")
	var entry: String = request.context.presentation.fields.entry_id
	var frame := {"expected_stage": "hospital", "playback_id": token + ":hospital", "role": "hospital",
		"transaction_id": request.completion_transaction_id + ":hospital", "presentation": request.context.presentation}
	var admitted := {entry: frame}
	if ledger.session_token != request.completion_transaction_id \
			or ledger.frozen_context != {"family": "hospital", "completion_transaction_id": request.completion_transaction_id, "entry_id": entry}:
		return _fail(&"reading_physical_owner_mismatch")
	if ledger.entry_contexts != admitted or checkpoint.entry_id != entry or checkpoint.frozen_context != frame \
			or checkpoint.stage != "hospital" or checkpoint.transaction_id != frame.transaction_id:
		return _fail(&"reading_entry_context_mismatch")
	if reading.boundary == "line":
		if not _valid_line_frontier(reading.frontier): return _fail(&"reading_session_invalid")
		if stage.get("state") != "active" or not snapshot.gameplay.pending_hospital:
			return _fail(&"reading_physical_boundary_mismatch")
	elif not reading.frontier.is_empty() or stage.get("state") != "completed" or snapshot.gameplay.pending_hospital \
			or not _hospital_reading_completed(stage, request, command_hash, token):
		return _fail(&"reading_physical_boundary_mismatch")
	var publications := {}
	for row: Variant in ledger.captions:
		if not _admit_reading_caption(row, publications) or row.beat.owning_entry_id != entry:
			return _fail(&"reading_caption_sequence_invalid")
	if ledger.captions.is_empty(): return _fail(&"reading_caption_sequence_invalid")
	if reading.boundary == "line" and (reading.frontier.line_id != ledger.captions.back().beat.line_id \
			or reading.frontier.publication_id != ledger.captions.back().publication_id):
		return _fail(&"reading_physical_boundary_mismatch")
	return {"ok": true, "value": {"entry_contexts": admitted.duplicate(true)}}

static func _hospital_reading_completed(stage: Dictionary, request: Dictionary, command_hash: String, token: String) -> bool:
	var facts := _dictionary(_dictionary(stage.get("receipt")).get("value"))
	var completion: Variant = facts.get("presentation_completion_receipt")
	if typeof(facts.get("required")) != TYPE_BOOL or not facts.required or not completion is Dictionary: return false
	var physical: Variant = completion.get("physical_completion_receipt")
	if not physical is Dictionary or not physical.get("result") is Dictionary or not FROZEN._primitive(physical.result): return false
	var expected_physical := {"owner_kind": "narrative", "physical_token": token, "command_sha256": command_hash,
		"completion_transaction_id": request.completion_transaction_id, "status": "completed", "result": physical.result}
	var expected := {"receipt_id": request.completion_transaction_id,
		"receipt_provenance": request.completion_transaction_provenance, "resolution_id": request.resolution_id,
		"stage_id": request.stage_id, "substage_id": request.substage_id, "route_id": request.route_id,
		"timeline_id": request.timeline_id, "command_sha256": command_hash, "physical_owner_kind": "narrative",
		"physical_token": token, "physical_completion_receipt": expected_physical}
	return physical == expected_physical and completion == expected

static func _dating(route: Dictionary, lifecycle: Dictionary, contacts: Dictionary, required: bool) -> Dictionary:
	var record: Variant = route.get("active_dating_challenge", {})
	if not route.has(DATING_KEY):
		return _fail(&"frozen_context_snapshot_required") if required and record is Dictionary and not record.is_empty() else _ok()
	var cache: Variant = route[DATING_KEY]
	if not cache is Dictionary or not _exact(cache, ["schema_version", "board_token", "entries"]) \
			or typeof(cache.schema_version) != TYPE_INT or cache.schema_version != 1 \
			or not FROZEN._field(cache.board_token, "id") or not cache.entries is Dictionary or cache.entries.is_empty():
		return _fail(&"frozen_context_cache_invalid")
	if not record is Dictionary or not record.get("context") is Dictionary or not record.get("spec") is Dictionary \
			or not record.get("applied_result") is Dictionary or not record.context.get("participants") is Array \
			or record.spec.get("board_token") != cache.board_token:
		return _fail(&"frozen_context_attempt_mismatch")
	var context: Dictionary = record.context
	var solo: bool = record.get("host") == "canonical_solo"
	if typeof(context.get("day")) != TYPE_INT or context.day not in range(1, 8) \
			or record.get("phase") not in ["pre_challenge", "preparing", "challenge", "cleared_awaiting_terminal_choice", "settlement_retry", "post_challenge", "completed"] \
			or (solo and (context.get("kind") != "solo" or context.participants.size() != 1)) \
			or (not solo and (record.get("host") != "canonical_pair" or context.get("kind") not in ["group", "twofriends_if_deferred"] \
				or context.participants != ["priscilla", "lavinia"])):
		return _fail(&"frozen_context_attempt_mismatch")
	for entry_id: Variant in cache.entries:
		if not entry_id is String: return _fail(&"frozen_context_cache_invalid")
		var checked := FROZEN.validated_view(entry_id, cache.entries[entry_id])
		if not checked.ok: return checked
		var fields: Dictionary = checked.value.fields
		var phase := str(fields.get("phase", ""))
		if phase not in ["pre_challenge", "post_challenge"] or fields.get("run_id") != lifecycle.get("run_id") \
				or fields.get("day") != context.get("day"):
			return _fail(&"frozen_context_attempt_mismatch")
		var allowed: Array = [_dating_entry(context, phase)]
		if not solo:
			var other := context.duplicate()
			other.kind = "twofriends_if_deferred" if context.kind == "group" else "group"
			allowed.append(_dating_entry(other, phase))
		if entry_id not in allowed: return _fail(&"frozen_context_attempt_mismatch")
		if not solo:
			if fields.stable_deck_state.form != record.get("pair_form"):
				return _fail(&"frozen_context_attempt_mismatch")
			if fields.pair_count_receipt == null and not _has_pair_rollover_source(lifecycle, contacts, int(context.day)):
				return _fail(&"frozen_context_pair_receipt_required")
			if fields.pair_count_receipt != null:
				var count: Dictionary = fields.pair_count_receipt
				var source: Variant = contacts.get("transaction_receipts", {}).get(count.transaction_id)
				var expected := count.duplicate()
				expected.erase("transaction_id")
				var window: Dictionary = _dictionary(source.get("pl_window")) if source is Dictionary else {}
				if not source is Dictionary or source.get("kind") != "resolve_day_end" or source.get("day") != context.day \
						or {"outcome": window.get("outcome"), "counts": window.get("counts"), "visible": window.get("visible")} != expected:
					return _fail(&"frozen_context_pair_receipt_required")
		if phase == "post_challenge":
			if record.get("phase") not in ["post_challenge", "completed"] or fields.attempt_id != cache.board_token \
					or fields.board_result != record.get("outcome") or fields.perfect_reasons != record.get("perfect_reasons"):
				return _fail(&"frozen_context_result_mismatch")
			if solo:
				var effect: Variant = record.applied_result.get("receipt")
				if not effect is Dictionary or not effect.get("terminal_fact") is Dictionary \
						or fields.relationship_outcome != record.get("relationship_outcome") \
						or fields.effect_receipt_id != effect.terminal_fact.get("transaction_id"):
					return _fail(&"frozen_context_effect_receipt_required")
				if fields.has("progression_window_result") and fields.progression_window_result != {
					"evaluated": effect.get("progression_evaluated"), "promotion_applied": effect.get("promotion_applied", false),
					"relationship_state": effect.get("relationship_state")}:
					return _fail(&"frozen_context_effect_receipt_required")
	if not cache.entries.has(_dating_entry(context, "pre_challenge")) \
			or (record.get("phase") in ["post_challenge", "completed"] and not cache.entries.has(_dating_entry(context, "post_challenge"))):
		return _fail(&"frozen_context_snapshot_required")
	return _ok()

static func _has_pair_rollover_source(lifecycle: Dictionary, contacts: Dictionary, day: int) -> bool:
	var plan: Variant = lifecycle.get("active_resolution_plan")
	if plan is Dictionary and plan.get("source_day") == day \
			and _stage(plan, "invitation_rollover").get("state") in ["pending", "active"]:
		return true
	for receipt: Dictionary in contacts.get("transaction_receipts", {}).values():
		if receipt.get("kind") == "resolve_day_end" and receipt.get("day") == day and receipt.get("pl_window") is Dictionary:
			return true
	return false

static func _dating_entry(context: Dictionary, phase: String) -> String:
	if context.kind == "solo": return "dating.solo.%s.day%d.%s" % [context.participants[0], int(context.day), phase]
	return "dating.%s.priscilla_lavinia.day%d.%s" % ["group" if context.kind == "group" else "twofriends", int(context.day), phase]

static func _hospital(route: Dictionary, lifecycle: Dictionary, contacts: Dictionary, gameplay: Dictionary, required: bool) -> Dictionary:
	var requests := {}
	if route.has(HOSPITAL_KEY):
		var cache: Variant = route[HOSPITAL_KEY]
		if not cache is Dictionary or not _exact(cache, ["schema_version", "requests"]) \
				or typeof(cache.schema_version) != TYPE_INT or cache.schema_version != 1 or not cache.requests is Dictionary:
			return _fail(&"hospital_frozen_context_invalid")
		requests = cache.requests
		for key: Variant in requests:
			var request: Variant = requests[key]
			var checked := HOSPITAL.validate_request(request)
			if not checked.ok: return checked
			if not key is String or request.resolution_id != key \
					or request.context.presentation.fields.qualifying_cause != "schedule_done":
				return _fail(&"hospital_frozen_request_mismatch")
			var sources := _hospital_sources(request.context, contacts)
			if not sources.ok: return sources
	var plan: Variant = lifecycle.get("active_resolution_plan")
	if plan is Dictionary:
		var stage := _stage(plan, "hospital_if_triggered")
		var request: Variant = requests.get(plan.get("resolution_id"))
		if request != null:
			if request.context.day != plan.get("source_day") or request.resolution_issuer_receipt != plan.get("resolution_issuer_receipt") \
					or request.stage_id != stage.get("transaction_id"):
				return _fail(&"hospital_frozen_request_mismatch")
			var accepted: Array = []
			var schedule_ids: Array = []
			for entry: Dictionary in plan.get("committed_schedule", {}).get("entries", []):
				if entry.get("action_kind") not in ["solo", "group"]: continue
				var source := CONTACT_STATE.get_schedule_source_receipt(contacts, str(entry.get("source_receipt_id", "")))
				if not source.get("ok", false): return source
				if source.value.receipt.get("action_id") != entry.get("action_id") \
						or source.value.receipt.get("participants") != entry.get("participants"):
					return _fail(&"hospital_frozen_source_mismatch")
				schedule_ids.append(entry.get("schedule_entry_id"))
				if entry.get("source_receipt_id") not in accepted: accepted.append(entry.get("source_receipt_id"))
			schedule_ids.sort()
			accepted.sort()
			if request.context.source_entry_ids != schedule_ids or request.context.presentation.fields.accepted_record_ids != accepted:
				return _fail(&"hospital_frozen_source_mismatch")
		elif required and ((stage.get("state") == "active" and gameplay.get("pending_hospital", false)) \
				or _dictionary(_dictionary(stage.get("receipt")).get("value")).get("required", false)):
			return _fail(&"hospital_frozen_context_required")
	return _ok()

static func _hospital_sources(context: Dictionary, contacts: Dictionary) -> Dictionary:
	var fields: Dictionary = context.presentation.fields
	var sylvia: Array = []
	for id: String in fields.accepted_record_ids:
		var source := CONTACT_STATE.get_schedule_source_receipt(contacts, id)
		if not source.get("ok", false): return source
		if source.value.receipt.get("day") != context.day: return _fail(&"hospital_frozen_source_mismatch")
		if source.value.receipt.get("participants") == ["sylvia"]: sylvia.append(id)
	if fields.unfulfilled_record_ids != fields.accepted_record_ids or fields.sylvia_eligible != (not sylvia.is_empty()):
		return _fail(&"hospital_frozen_source_mismatch")
	var id: Variant = fields.sylvia_witness_receipt_id
	if id != null:
		var witness: Variant = contacts.get("sylvia_hospital_witness_receipts", {}).get(id)
		if not witness is Dictionary or witness.get("resolution_kind") != fields.qualifying_cause \
				or witness.get("source_receipt_id") not in sylvia or witness.get("care_followup_day") != context.day + 1:
			return _fail(&"hospital_frozen_witness_mismatch")
		if fields.qualifying_cause == "schedule_done" and witness.get("schedule_entry_id") not in context.source_entry_ids:
			return _fail(&"hospital_frozen_witness_mismatch")
	return _ok()

static func _stage(plan: Dictionary, id: String) -> Dictionary:
	for stage: Dictionary in plan.get("stages", []):
		if stage.get("stage_id") == id: return stage
	return {}

static func _contact_sources(contacts: Dictionary, full: bool) -> Dictionary:
	for key: String in ["transaction_receipts", "schedule_source_receipts", "sylvia_hospital_witness_receipts"]:
		var index: Variant = contacts.get(key, {})
		if not index is Dictionary: return _fail(&"frozen_run_contact_sources_invalid")
		for row: Variant in index.values():
			if not row is Dictionary: return _fail(&"frozen_run_contact_sources_invalid")
	return CONTACT_STATE.validate_state(contacts) if full else _ok()

static func _exact(value: Dictionary, keys: Array) -> bool:
	return FROZEN._exact(value, keys)

static func _dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _ok() -> Dictionary:
	return {"ok": true, "value": {}}

static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "message": str(code), "details": {}}



static func _saved_run_failure(snapshot: Dictionary, phase: String) -> Dictionary:
	var result := _fail(&"reading_saved_run_required")
	result["details"] = {"phase": phase, "schema_version": snapshot.get("schema_version"),
		"route_id": snapshot.get("route_id"),
		"sections": snapshot.keys()}
	return result
