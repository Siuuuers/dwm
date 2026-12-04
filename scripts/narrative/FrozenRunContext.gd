class_name FrozenRunContext
extends RefCounted

const FROZEN := preload("res://scripts/narrative/FrozenPresentationContext.gd")
const READING_NEXT := preload("res://scripts/narrative/ReadingTraversalOperation.gd")
const SCENE_ENTRIES := preload("res://scripts/narrative/DialogicEntryManifest.gd")
const SCENE_LEDGER := preload("res://scripts/narrative/NarrativeCaptionLedger.gd")
const SCENE_READING := preload("res://scripts/narrative/SoloReadingSession.gd")

static func validate(snapshot: Dictionary) -> Dictionary:
	var checkpoint: Variant = snapshot.get("narrative_checkpoint")
	if not checkpoint is Dictionary: return _fail(&"reading_session_invalid")
	if not _exact(checkpoint, ["content_version", "entry_id", "frozen_context", "manifest_fingerprint",
			"stage", "transaction_id", "reading_session"]) \
			or typeof(checkpoint.get("content_version")) != TYPE_INT or checkpoint.content_version <= 0 \
			or not checkpoint.get("frozen_context") is Dictionary:
		return _fail(&"reading_session_invalid")
	for key: String in ["entry_id", "manifest_fingerprint", "stage", "transaction_id"]:
		if not FROZEN._field(checkpoint[key], "id"): return _fail(&"reading_session_invalid")
	var supplied_reading: Variant = checkpoint.get("reading_session")
	if not supplied_reading is Dictionary: return _fail(&"reading_session_invalid")
	if supplied_reading.get("schema_version") == 5:
		var projected: Dictionary = SCENE_READING.player_checkpoint_view(checkpoint)
		if not projected.ok: return projected
		checkpoint = projected.value
	var timer:=Time.get_ticks_usec()
	var expanded: Dictionary = SCENE_READING.expanded_checkpoint_view(checkpoint)
	var elapsed:=Time.get_ticks_usec()-timer
	if Engine.has_meta("f5_build_timings") and expanded.ok:
		var trace:Dictionary=Engine.get_meta("f5_build_timings")
		trace["frozen_expand_us"]=elapsed
		trace["frozen_count"]=int(trace.get("frozen_count",0))+1
		trace["same_input"]=is_same(checkpoint,Engine.get_meta("first_input",{}))
		trace["same_output"]=expanded.value==Engine.get_meta("first_expansion",{})
		trace["schema"]=int(checkpoint.reading_session.schema_version)
		Engine.remove_meta("first_expansion")
		Engine.remove_meta("first_input")
	if not expanded.ok: return expanded
	checkpoint = expanded.value
	var scene := _validate_scene_envelope(checkpoint)
	if not scene.ok: return scene
	if snapshot.get("schema_version") != 9 or snapshot.get("route_id") != "scene" \
			or not snapshot.get("scene") is Dictionary:
		return _saved_run_failure(snapshot, "scene_envelope")
	return derive_current_scene_frames(snapshot.scene, checkpoint.reading_session)

static func derive_current_scene_frames(scene: Dictionary, reading: Dictionary) -> Dictionary:
	if not READING_NEXT.valid_scene_reading_shape(reading): return _fail(&"reading_session_invalid")
	var occurrence: Variant = scene.get("active_occurrence_id")
	var entry_id: Variant = scene.get("entry_id")
	if not FROZEN._field(occurrence, "id") or not FROZEN._field(entry_id, "id") \
			or scene.get("registration_sha256") != SCENE_ENTRIES.scene_registration_fingerprint() \
			or reading.registration_sha256 != scene.registration_sha256 \
			or reading.occurrence_id != occurrence or reading.entry_id != entry_id:
		return _fail(&"reading_scene_admission_invalid")
	var registered := SCENE_ENTRIES.scene_contract_tables()
	if not registered.ok: return registered
	var role: String = "contact" if scene.get("return_to") != null else "scene"
	var found := false
	for row: Dictionary in registered.bundle.targets:
		if row.target.entry_id == entry_id and row.target.kind == role:
			found = true
	if not found: return _fail(&"reading_scene_admission_invalid")
	var frame := FROZEN.build_scene_frame(entry_id, occurrence)
	if not frame.ok: return frame
	var frames := {SCENE_LEDGER.scene_frame_key(occurrence, entry_id): frame.value}
	if reading.ledger.entry_contexts != frames: return _fail(&"reading_entry_context_mismatch")
	return {"ok": true, "value": {"entry_contexts": frames}}

static func _validate_scene_envelope(checkpoint: Dictionary) -> Dictionary:
	var reading: Variant = checkpoint.get("reading_session")
	if not reading is Dictionary or not READING_NEXT.valid_scene_reading_shape(reading):
		return _fail(&"reading_session_invalid")
	if reading.next_operation != null:
		var operation := READING_NEXT._validate_scene_operation(reading, checkpoint.entry_id)
		if not operation.ok: return operation
	var selected := SCENE_ENTRIES.scene_registration_fingerprint()
	if selected.is_empty() or checkpoint.manifest_fingerprint != selected \
			or reading.registration_sha256 != selected:
		return _fail(&"reading_scene_registration_mismatch")
	if reading.ledger.frozen_context != {"family": "scene", "session_token": reading.ledger.session_token,
			"registration_sha256": selected}:
		return _fail(&"reading_scene_context_mismatch")
	var current := SCENE_LEDGER._scene_frame_view(reading.ledger.entry_contexts,
		reading.occurrence_id, reading.entry_id)
	if not current.ok: return current
	if checkpoint.entry_id != reading.entry_id or checkpoint.frozen_context != current.value \
			or checkpoint.stage != "scene" or checkpoint.transaction_id != current.value.transaction_id:
		return _fail(&"reading_entry_context_mismatch")
	return {"ok": true, "value": {}}

static func _exact(value: Dictionary, keys: Array) -> bool:
	return FROZEN._exact(value, keys)

static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "message": str(code), "details": {}}



static func _saved_run_failure(snapshot: Dictionary, phase: String) -> Dictionary:
	var result := _fail(&"reading_saved_run_required")
	result["details"] = {"phase": phase, "schema_version": snapshot.get("schema_version"),
		"route_id": snapshot.get("route_id"),
		"sections": snapshot.keys()}
	return result
