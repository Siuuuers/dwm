class_name CaptionWitnessLedger
extends RefCounted

const REGISTRY := preload("res://scripts/narrative/NarrativeCaptionRegistry.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")

static func describe(beat: Dictionary) -> Dictionary:
	if not REGISTRY.valid_beat(beat): return _fail(&"invalid_caption_witness")
	var standard := {"content_revision": "1", "variant_id": beat.beat_id}
	var id := _revision_one_id(beat) if beat.presentation_signature == standard else WRITER.sha256(beat)
	if id.is_empty(): return _fail(&"invalid_caption_witness")
	return {"ok": true, "value": {"witness_id": id}}


static func _revision_one_id(beat: Dictionary) -> String:
	if WRITER._ordinary_ascii.search(beat.beat_id + beat.line_id + beat.owning_entry_id) == null:
		return WRITER.sha256(beat)
	const FORMAT := '{"beat_id":"%s","line_id":"%s","owning_entry_id":"%s","presentation_signature":{"content_revision":"1","variant_id":"%s"}}'
	return (FORMAT % [beat.beat_id, beat.line_id, beat.owning_entry_id, beat.beat_id]).sha256_text()


static func validate(value: Variant) -> Dictionary:
	if not value is Dictionary: return _fail(&"invalid_caption_witness_ledger")
	for key: Variant in value:
		if not key is String or not value[key] is Dictionary:
			return _fail(&"invalid_caption_witness_ledger")
		var described := describe(value[key])
		if not described.ok or described.value.witness_id != key:
			return _fail(&"invalid_caption_witness_ledger")
	return {"ok": true}


static func contains(ledger: Dictionary, beat: Dictionary) -> bool:
	var described := describe(beat)
	return described.ok and ledger.has(described.value.witness_id) \
		and ledger[described.value.witness_id] == beat


static func preserves(before: Dictionary, after: Dictionary) -> bool:
	for key: String in before:
		if not after.has(key) or after[key] != before[key]: return false
	return true


static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "path": "witnessed_caption_variants"}
