class_name CaptionWitnessLedger
extends RefCounted

const REGISTRY := preload("res://scripts/narrative/NarrativeCaptionRegistry.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")

static func describe(beat: Dictionary) -> Dictionary:
	var id := _witness_id(beat)
	if id.is_empty(): return _fail(&"invalid_caption_witness")
	return {"ok": true, "value": {"witness_id": id}}


static func _witness_id(beat: Dictionary) -> String:
	if not REGISTRY.valid_beat(beat): return ""
	var standard := {"content_revision": "1", "variant_id": beat.beat_id}
	return _revision_one_id(beat) if beat.presentation_signature == standard else WRITER.sha256(beat)


static func _revision_one_id(beat: Dictionary) -> String:
	if WRITER._outside_plain_ascii.search(beat.beat_id + beat.line_id + beat.owning_entry_id) != null:
		return WRITER.sha256(beat)
	var id: String = beat.beat_id
	return ('{"beat_id":"' + id + '","line_id":"' + beat.line_id + '","owning_entry_id":"' + beat.owning_entry_id \
		+ '","presentation_signature":{"content_revision":"1","variant_id":"' + id + '"}}').sha256_text()


static func validate(value: Variant) -> Dictionary:
	if not value is Dictionary: return _fail(&"invalid_caption_witness_ledger")
	for key: Variant in value:
		if not key is String or key.is_empty() or not value[key] is Dictionary or _witness_id(value[key]) != key:
			return _fail(&"invalid_caption_witness_ledger")
	return {"ok": true}


static func contains(ledger: Dictionary, beat: Dictionary) -> bool:
	var id := _witness_id(beat)
	return not id.is_empty() and ledger.has(id) and ledger[id] == beat


static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "path": "witnessed_caption_variants"}
