class_name CaptionWitnessLedger
extends RefCounted

const REGISTRY := preload("res://scripts/narrative/NarrativeCaptionRegistry.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")

var _recent: Array[Dictionary] = [{}, {}]
var _ids: Array[String] = ["", ""]
var _next := 0


static func invalid_witness() -> Dictionary:
	return _fail(&"invalid_caption_witness")


static func witness_id(beat: Dictionary, lookup: CaptionWitnessLedger = null) -> String:
	if not REGISTRY.valid_beat(beat): return ""
	var signature: Dictionary = beat.presentation_signature
	if signature.size() != 2 or not is_same(signature.get("content_revision"), "1") \
			or not is_same(signature.get("variant_id"), beat.beat_id):
		return WRITER.sha256(beat)
	var id := _revision_one_id(beat)
	if lookup != null and beat.is_read_only() and signature.is_read_only() and not id.is_empty():
		lookup._recent[lookup._next] = beat
		lookup._ids[lookup._next] = id
		lookup._next = 1 - lookup._next
	return id


static func _revision_one_id(beat: Dictionary, derived_from_line := false) -> String:
	var id: String = beat.beat_id
	var line: String = beat.line_id
	var entry: String = beat.owning_entry_id
	if WRITER._outside_plain_ascii.search(line if derived_from_line else id + line + entry) != null: return WRITER.sha256(beat)
	return "".join(['{"beat_id":"', id, '","line_id":"', line, '","owning_entry_id":"', entry,
		'","presentation_signature":{"content_revision":"1","variant_id":"', id, '"}}']).sha256_text()


static func validate(value: Variant) -> Dictionary:
	if not value is Dictionary: return _fail(&"invalid_caption_witness_ledger")
	for key: Variant in value:
		if not key is String or key.is_empty() or not value[key] is Dictionary or witness_id(value[key]) != key:
			return _fail(&"invalid_caption_witness_ledger")
	return {"ok": true}


func contains(ledger: Dictionary, beat: Dictionary) -> bool:
	if ledger.is_empty(): return false
	if is_same(_recent[0], beat): return ledger.get(_ids[0]) == beat
	if is_same(_recent[1], beat): return ledger.get(_ids[1]) == beat
	var id := witness_id(beat, self)
	return not id.is_empty() and ledger.get(id) == beat


static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "path": "witnessed_caption_variants"}
