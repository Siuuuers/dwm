class_name CaptionWitnessLedger
extends RefCounted

const REGISTRY := preload("res://scripts/narrative/NarrativeCaptionRegistry.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")

static var trace_calls:=0
static var trace_usec:=0

static func describe(beat: Dictionary) -> Dictionary:
	var start:=Time.get_ticks_usec()
	var result:=_trace_describe(beat)
	trace_usec+=Time.get_ticks_usec()-start
	trace_calls+=1
	return result

static func _trace_describe(beat: Dictionary) -> Dictionary:
	if not REGISTRY.valid_beat(beat): return _fail(&"invalid_caption_witness")
	if beat.presentation_signature == {"content_revision": "1", "variant_id": beat.beat_id} \
			and WRITER._can_use_native_encoder([beat.beat_id, beat.line_id, beat.owning_entry_id]):
		return {"ok": true, "value": {"witness_id": JSON.stringify(beat, "", true).sha256_text()}}
	var encoded := WRITER.stringify(beat)
	if not encoded.ok: return _fail(&"invalid_caption_witness")
	return {"ok": true, "value": {"witness_id": str(encoded.value).sha256_text()}}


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
