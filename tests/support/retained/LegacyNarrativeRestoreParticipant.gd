extends RefCounted
## Historical non-Scene checkpoints used by retained dialogue and reading diagnostics.

const SCHEMA := preload("res://scripts/narrative/NarrativeCheckpointSchema.gd")
const ENTRY_MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")
const FROZEN_RUN := preload("res://tests/support/retained/CalendarReadingCheckpoint.gd")

const _CONTENT_CODES := [
	&"unregistered_event", &"illegal_successor", &"event_index_mismatch",
	&"event_kind_mismatch", &"semantic_id_mismatch", &"timeline_mismatch", &"fingerprint_mismatch",
]

const _SEMANTIC_PLAN_KEYS := ["content_version", "entry_id", "frozen_context",
	"manifest_fingerprint", "stage", "transaction_id"]
const _RESUME_CHECKPOINT_KEYS := ["content_version", "entry_id", "frozen_context", "stage",
	"transaction_id"]
const _PHYSICAL_LOCATOR_KEYS := ["label", "path", "timeline_id", "timeline_path"]
const _SEMANTIC_CONTENT_CODES := [
	&"entry_resolution_failed", &"ENTRY_MANIFEST_UNKNOWN_ENTRY", &"ENTRY_MANIFEST_RETIRED_ENTRY",
	&"entry_master_missing", &"entry_record_missing", &"entry_content_version_mismatch",
]
const _READING_CONTENT_CODES := [
	&"reading_catalogue_unavailable", &"reading_catalogue_mismatch", &"reading_line_unavailable",
	&"reading_line_content_mismatch", &"reading_line_ambiguous", &"reading_entry_mismatch",
]

static var _document_fingerprint := ""

var _owner: Object = null
var _catalog: Object = null
var _pending_semantic_plan: Dictionary = {}

func _init(owner: Object, catalog: Object = null) -> void:
	_owner = owner
	_catalog = catalog if catalog != null else preload("res://scripts/data/DialogicTimelineCatalog.gd")

func prepare(input: Dictionary) -> Dictionary:
	if typeof(input.get("narrative_checkpoint")) != TYPE_DICTIONARY:
		return _fail(&"invalid_narrative_input", "narrative participant requires a narrative_checkpoint")
	if typeof(input.get("content_version")) != TYPE_INT:
		return _fail(&"invalid_narrative_input", "narrative participant requires a content_version")
	var checkpoint: Dictionary = input["narrative_checkpoint"]
	if checkpoint.has("reading_session"):
		return _prepare_reading(checkpoint, input.get("snapshot"))
	if checkpoint.has("entry_id"):
		return _prepare_semantic(checkpoint)
	if not _has_nonempty_playhead(checkpoint):
		return {"ok": true, "code": &"ok", "value": {"narrative_plan": {"narrative_checkpoint": checkpoint.duplicate(true)}}}
	var timeline_id := str(checkpoint.get("timeline_id", ""))
	var resolved: Dictionary = _catalog.get_record(timeline_id)
	if not resolved.get("ok", false):
		return _content_unavailable("unknown timeline: " + timeline_id)
	var record: Dictionary = resolved["value"]
	if str(record.get("content_fingerprint", "")) != str(checkpoint.get("content_fingerprint", "")):
		return _content_unavailable("content fingerprint drifted for " + timeline_id)
	var validated: Dictionary = SCHEMA.validate(checkpoint, record)
	if not validated.get("ok", false):
		if validated.get("code") in _CONTENT_CODES:
			return _content_unavailable(str(validated.get("message", "")))
		return _fail(&"invalid_narrative_checkpoint", str(validated.get("message", "")))
	var post_event: Dictionary = checkpoint["post_event"]
	var plan := {
		"narrative_checkpoint": validated.value,
		"position": str(post_event["position"]),
		"resume_event_index": post_event.get("event_index"),
		"timeline_id": timeline_id,
		"timeline_path": _catalog.get_timeline_path(timeline_id, "en"),
	}
	return {"ok": true, "code": &"ok", "value": {"narrative_plan": plan}}

func apply_silent(plan: Dictionary) -> Dictionary:
	if typeof(plan.get("route_ready_token")) != TYPE_DICTIONARY:
		return _fail(&"missing_route_ready_token", "narrative apply requires the route-ready token")
	var checkpoint := _projected(plan) if plan.has("entry_id") or plan.has("reading_session") else plan
	var pause_pending: bool = _owner.has_method("is_pause_restore_pending") and _owner.is_pause_restore_pending()
	if plan.has("reading_session"):
		if not pause_pending and _owner.has_active_playback():
			return _fail(&"narrative_playback_active", "a narrative playback is standing; the reading restore cannot be staged")
		var staged: Dictionary = _owner.stage_reading_restore(checkpoint)
		if not staged.get("ok", false): return staged
	if pause_pending:
		return _owner.stage_pause_restore(checkpoint if plan.has("entry_id") else plan, plan.has("entry_id"))
	if plan.has("entry_id"):
		if _owner.has_active_playback():
			return _fail(&"narrative_playback_active",
				"a narrative playback is standing; the semantic restore cannot be staged")
		_pending_semantic_plan = checkpoint.duplicate(true) if plan.has("reading_session") else checkpoint
		return {"ok": true, "code": &"ok"}
	return _owner.apply_restore_silent(plan)

func capture() -> Dictionary:
	return _owner.capture_restore_state()

func rollback_silent(backup: Dictionary) -> Dictionary:
	_pending_semantic_plan = {}
	return _owner.rollback_restore_silent(backup)

func finalize() -> Dictionary:
	if _owner.has_method("is_pause_restore_pending") and _owner.is_pause_restore_pending():
		return _owner.finalize_pause_restore()
	if _pending_semantic_plan.is_empty():
		return _owner.finalize_restore()
	var checkpoint: Dictionary = _pending_semantic_plan
	_pending_semantic_plan = {}
	return _owner.resume_entry(checkpoint)

func _prepare_semantic(checkpoint: Dictionary) -> Dictionary:
	if FROZEN_RUN._is_scene_checkpoint(checkpoint):
		return _fail(&"invalid_narrative_checkpoint", "scene_owner_validation_unavailable")
	for key: String in _PHYSICAL_LOCATOR_KEYS:
		if checkpoint.has(key):
			return _fail(&"invalid_narrative_checkpoint",
				"a semantic entry checkpoint may not carry the physical locator " + key)
	if not _exact_keys(checkpoint, _SEMANTIC_PLAN_KEYS):
		return _fail(&"invalid_narrative_checkpoint",
			"semantic checkpoint keys must be exactly " + str(_SEMANTIC_PLAN_KEYS))
	for key: String in ["entry_id", "manifest_fingerprint", "stage", "transaction_id"]:
		if typeof(checkpoint[key]) != TYPE_STRING or str(checkpoint[key]).is_empty():
			return _fail(&"invalid_narrative_checkpoint",
				"a semantic entry checkpoint requires a nonempty String " + key)
	if typeof(checkpoint["content_version"]) != TYPE_INT or int(checkpoint["content_version"]) <= 0:
		return _fail(&"invalid_narrative_checkpoint",
			"a semantic entry checkpoint requires a positive int content_version")
	var live := _entry_document_fingerprint()
	if live.is_empty():
		return _content_unavailable("the shipped entry document is unavailable or unfingerprintable")
	if str(checkpoint["manifest_fingerprint"]) != live:
		return _content_unavailable("entry manifest fingerprint drifted")
	var validated: Dictionary = _owner.validate_resume_checkpoint(_projected(checkpoint))
	if not validated.get("ok", false):
		if validated.get("code") in _SEMANTIC_CONTENT_CODES:
			return _content_unavailable("%s is unmappable: %s"
				% [str(checkpoint["entry_id"]), String(validated.get("code", &""))])
		return _fail(&"invalid_narrative_checkpoint", str(validated.get("message", "")))
	var plan := {}
	for key: String in _SEMANTIC_PLAN_KEYS:
		plan[key] = checkpoint[key]
	plan["frozen_context"] = (checkpoint["frozen_context"] as Dictionary).duplicate(true)
	return {"ok": true, "code": &"ok", "value": {"narrative_plan": plan}}

func _prepare_reading(checkpoint: Dictionary, snapshot: Variant) -> Dictionary:
	if checkpoint.size() != _SEMANTIC_PLAN_KEYS.size() + 1 or not checkpoint.has_all(_SEMANTIC_PLAN_KEYS):
		return _fail(&"invalid_narrative_checkpoint", "reading checkpoint requires its versioned semantic envelope")
	if not snapshot is Dictionary or snapshot.get("narrative_checkpoint") != checkpoint:
		return _fail(&"invalid_narrative_input", "reading restoration requires the complete matching saved Run")
	var frozen := FROZEN_RUN.validate_reading_checkpoint(snapshot.narrative_checkpoint, snapshot) if FROZEN_RUN._is_scene_checkpoint(checkpoint) \
		else FROZEN_RUN.validate_reading_checkpoint(checkpoint, snapshot)
	if not frozen.get("ok", false):
		return _fail(&"invalid_narrative_checkpoint", str(frozen.get("code", "")))
	var semantic := checkpoint.duplicate()
	semantic.erase("reading_session")
	var base := _prepare_semantic(semantic)
	if not base.get("ok", false): return base
	if not _owner.has_method("validate_reading_checkpoint") or not _owner.has_method("stage_reading_restore"):
		return _content_unavailable("the reading catalogue is unavailable")
	var checked: Dictionary = _owner.validate_reading_checkpoint(checkpoint, frozen.value.entry_contexts)
	if not checked.get("ok", false):
		if checked.get("code") in _READING_CONTENT_CODES or checked.get("code") in _SEMANTIC_CONTENT_CODES:
			return _content_unavailable("the saved reading catalogue is unavailable or incompatible")
		return _fail(&"invalid_narrative_checkpoint", str(checked.get("code", "")))
	base.value.narrative_plan["reading_session"] = checkpoint.reading_session.duplicate(true)
	return base

static func _projected(source: Dictionary) -> Dictionary:
	var projected := {}
	var keys := _SEMANTIC_PLAN_KEYS if source.has("reading_session") else _RESUME_CHECKPOINT_KEYS
	for key: String in keys:
		projected[key] = source.get(key)
	if source.has("reading_session"):
		projected["reading_session"] = source.get("reading_session")
	return projected

static func _entry_document_fingerprint() -> String:
	if not _document_fingerprint.is_empty():
		return _document_fingerprint
	var loaded: Dictionary = ENTRY_MANIFEST.load_default(false)
	if not loaded.get("ok", false):
		return ""
	_document_fingerprint = str(ENTRY_MANIFEST.fingerprint(loaded["value"]))
	return _document_fingerprint

static func _exact_keys(target: Dictionary, keys: Array) -> bool:
	return target.size() == keys.size() and target.has_all(keys)

static func _has_nonempty_playhead(checkpoint: Dictionary) -> bool:
	if checkpoint.is_empty():
		return false
	for key: String in ["timeline_id", "line_id", "marker_id"]:
		if str(checkpoint.get(key, "")) != "":
			return true
	return false

static func _content_unavailable(message: String) -> Dictionary:
	return {"ok": false, "code": &"NARRATIVE_CONTENT_UNAVAILABLE", "message": message,
		"details": {"cause": {"reason": "content_unavailable"}}}

static func _fail(code: StringName, message: String) -> Dictionary:
	return {"ok": false, "code": code, "message": message}


