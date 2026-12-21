class_name NarrativeCaptionRegistry
extends RefCounted

const FROZEN := preload("res://scripts/narrative/FrozenPresentationContext.gd")
const FIELDS := ["beat_id", "line_id", "owning_entry_id", "presentation_signature"]

static func check_document(document: Dictionary, entry_ids: Variant = null) -> Dictionary:
	if not FROZEN._exact(document, ["kind", "schema_version", "beats"]) \
			or document.get("kind") != "narrative_caption_registry" \
			or typeof(document.get("schema_version")) != TYPE_INT or document.schema_version != 1 \
			or not document.get("beats") is Array or document.beats.is_empty():
		return _fail(&"caption_registry_invalid")
	var beats := {}
	var lines := {}
	for row: Variant in document.beats:
		if not valid_beat(row): return _fail(&"caption_registration_invalid")
		if entry_ids != null and not entry_ids.has(row.owning_entry_id): return _fail(&"caption_entry_unregistered")
		if beats.has(row.beat_id) or lines.has(row.line_id): return _fail(&"caption_registration_duplicate")
		beats[row.beat_id] = true
		lines[row.line_id] = true
	return {"ok": true}

static func valid_beat(value: Variant) -> bool:
	if not value is Dictionary or value.size() != FIELDS.size(): return false
	var beat: Dictionary = value
	var id: Variant = beat.get("beat_id")
	var line: Variant = beat.get("line_id")
	var entry: Variant = beat.get("owning_entry_id")
	var signature: Variant = beat.get("presentation_signature")
	return id is String and not id.strip_edges().is_empty() \
		and line is String and not line.strip_edges().is_empty() \
		and entry is String and not entry.strip_edges().is_empty() \
		and signature is Dictionary and not signature.is_empty() and FROZEN._primitive(signature)

static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code}
