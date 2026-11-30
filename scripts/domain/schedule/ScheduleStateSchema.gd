class_name ScheduleStateSchema
extends RefCounted


const _CANONICAL_WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")

const SCHEMA_VERSION := 1


static func canonical_json(value: Variant) -> Dictionary:
	var emitted: Dictionary = _CANONICAL_WRITER.stringify(value)
	if not emitted.get("ok", false):
		return {"ok": false, "code": &"noncanonical_value", "message": "the value is not canonically representable",
			"details": {"cause": emitted.get("code", &"")}}
	return {"ok": true, "code": &"ok", "value": {"text": emitted.value}, "receipt": {}}


static func canonical_sha256(value: Variant) -> Dictionary:
	var canonical := canonical_json(value)
	if not canonical.get("ok", false):
		return canonical
	return {"ok": true, "code": &"ok", "value": {"sha256": canonical.value.text.sha256_text()}, "receipt": {}}
