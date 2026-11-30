class_name DesktopPublicationLedger
extends RefCounted


const FIXED_PATH := "desktop-publications.json"
const SCHEMA_VERSION := 1

const KINDS: Array[String] = ["causal_sequence", "action_source", "board_fate"]

const PUBLICATION_KEYS := {
	"causal_sequence": ["admission_checkpoint_receipt", "causal_sequence_receipt"],
	"action_source": ["action_candidate_sha256", "action_receipt"],
	"board_fate": ["board_candidate", "board_fate_receipt"],
}
const _PUBLICATION_RECEIPT_MEMBER := {
	"causal_sequence": "", "action_source": "action_receipt", "board_fate": "board_fate_receipt",
}
const _RECEIPT_ID_PATH := {
	"causal_sequence": ["causal_sequence_receipt", "receipt_id"],
	"action_source": ["commit_receipt_id"],
	"board_fate": ["receipt_id"],
}

const DOCUMENT_KEYS: Array[String] = ["records", "schema_version"]
const RECORD_KEYS: Array[String] = [
	"key", "kind", "publication", "publication_sha256", "semantic_receipt",
]
const _REQUIRED_STORAGE_CAPABILITY: Array[String] = [
	"describe_root", "exists", "reconcile", "write_atomic",
]

const _DOCUMENT_SCHEMA := {
	"$schema": "https://json-schema.org/draft/2020-12/schema",
	"type": "object",
	"additionalProperties": false,
	"properties": {
		"schema_version": {"const": 1},
		"records": {"type": "object"},
	},
	"required": ["schema_version", "records"],
}

const _RECORD_SCHEMA := {
	"type": "object",
	"additionalProperties": false,
	"properties": {
		"key": {"type": "string", "minLength": 1},
		"kind": {"enum": ["causal_sequence", "action_source", "board_fate"]},
		"publication": {"type": "object"},
		"publication_sha256": {"type": "string", "minLength": 64},
		"semantic_receipt": {"type": "object"},
	},
	"required": ["key", "kind", "publication", "publication_sha256", "semantic_receipt"],
}

const _JSON := preload("res://scripts/validation/StrictJson.gd")
const _CANON := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const _SCHEMA_CHECK := preload("res://scripts/validation/JsonSchemaValidator.gd")

var _storage: Object = null
var _cached_document: Dictionary = {}
var _validated_text_documents: Dictionary = {}
var _validated_text_order: Array[String] = []
var _cached_text := ""


func configure(storage: Object) -> Dictionary:
	if storage == null:
		return _rejected(&"publication_ledger_storage_unbound", "a storage object is required")
	var missing := _first_missing_capability(storage)
	if not missing.is_empty():
		return _rejected(&"publication_ledger_storage_invalid", "storage is missing " + missing)
	if str(storage.call(&"describe_root")).strip_edges().is_empty():
		return _rejected(&"publication_ledger_storage_unrooted",
			"storage must describe an already-approved application root")
	if _storage == storage:
		return _accepted({"already_configured": true})
	if _storage != null:
		return _rejected(&"publication_ledger_already_configured", "a different root owner is already bound")
	_storage = storage
	_cached_document = {}
	_cached_text = ""
	_validated_text_documents = {}
	_validated_text_order = []
	return _accepted({"already_configured": false})


func load(include_document: bool = true) -> Dictionary:
	var gate := _require_bound("load")
	if not gate.is_empty():
		return gate
	var refreshed := _refresh_from_disk()
	if not refreshed.get("ok", false) or not include_document:
		return refreshed
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(_cached_document)
	return _accepted({"document": _cached_document})


func _refresh_from_disk() -> Dictionary:
	if not bool(_storage.call(&"exists", FIXED_PATH)):
		var seed_error := _seed_empty_document()
		if not seed_error.is_empty():
			return seed_error
	var reconciled: Dictionary = _storage.call(&"reconcile", FIXED_PATH, Callable(self, "_parse_known_storage_witness"))
	if not reconciled.get("ok", false):
		return _from_storage_failure(reconciled)
	if not reconciled.get("exists", false):
		return _rejected(&"publication_ledger_unreadable", "the seeded document is unexpectedly absent")
	var text := str(reconciled.get("text", ""))
	var parsed: Dictionary = _parse_known_document(text)
	if not parsed.get("ok", false):
		return parsed
	_cached_document = parsed["value"]
	_cached_text = text
	return {"ok": true}


func _seed_empty_document() -> Dictionary:
	var body := _digest_source(_empty_document())
	if body.is_empty():
		return _rejected(&"publication_ledger_serialization_failed", "the empty document is not canonicalizable")
	var seeded: Dictionary = _storage.call(&"write_atomic", FIXED_PATH, body + "\n", Callable(self, "_parse_known_storage_witness"), true)
	if not seeded.get("ok", false):
		return _from_storage_failure(seeded)
	return {}


func _parse_known_storage_witness(text: String) -> Dictionary:
	if _validated_text_documents.has(text):
		_touch_validated_text(text)
	else:
		var parsed: Dictionary = _JSON.parse_object(text)
		if not parsed.ok: return parsed
		_remember_validated_text(text, parsed.value, false)
	return {"ok": true, "code": &"ok", "value": {}}


func _parse_known_document(text: String) -> Dictionary:
	var document: Dictionary
	if _validated_text_documents.has(text):
		_touch_validated_text(text)
		var known: Dictionary = _validated_text_documents[text]
		document = known["document"]
		if bool(known["schema_validated"]):
			return {"ok": true, "code": &"ok", "value": document}
	else:
		var parsed: Dictionary = _JSON.parse_object(text)
		if not parsed.get("ok", false):
			return _rejected(&"publication_ledger_malformed", "the durable document is not strict JSON")
		document = parsed["value"]
	var shape_error := _document_shape_error(document)
	if not shape_error.is_empty():
		return _rejected(&"publication_ledger_schema_invalid", shape_error)
	_remember_validated_text(text, document)
	return {"ok": true, "code": &"ok", "value": document}


func _remember_validated_text(text: String, document: Dictionary, schema_validated: bool = true) -> void:
	_validated_text_documents[text] = {
		"document": document,
		"schema_validated": schema_validated,
	}
	_touch_validated_text(text)
	while _validated_text_order.size() > 3:
		_validated_text_documents.erase(_validated_text_order.pop_front())


func _touch_validated_text(text: String) -> void:
	_validated_text_order.erase(text)
	_validated_text_order.append(text)


func _document_shape_error(document: Variant) -> String:
	if typeof(document) != TYPE_DICTIONARY:
		return "document must be a dictionary"
	var top_error := _mismatched_members(document as Dictionary, DOCUMENT_KEYS)
	if not top_error.is_empty():
		return top_error
	if int((document as Dictionary).get("schema_version", -1)) != SCHEMA_VERSION \
			or typeof((document as Dictionary)["schema_version"]) != TYPE_INT:
		return "schema_version must be the integer " + str(SCHEMA_VERSION)
	var records: Variant = (document as Dictionary)["records"]
	if typeof(records) != TYPE_DICTIONARY:
		return "records must be a dictionary"
	var against_schema: Dictionary = _SCHEMA_CHECK.check(document, _DOCUMENT_SCHEMA)
	if not against_schema.get("ok", false):
		return str(against_schema.get("message", "document rejected by schema"))
	for record_key: Variant in records as Dictionary:
		if typeof(record_key) != TYPE_STRING or str(record_key).strip_edges().is_empty():
			return "every record key must be a nonblank String"
		var record_error := _record_shape_error((records as Dictionary)[record_key], str(record_key))
		if not record_error.is_empty():
			return record_error
	return ""


func _record_shape_error(candidate: Variant, expected_key: String,
		known_publication_digest: String = "") -> String:
	if typeof(candidate) != TYPE_DICTIONARY:
		return "record at " + expected_key + " must be a dictionary"
	var record: Dictionary = candidate
	var member_error := _mismatched_members(record, RECORD_KEYS)
	if not member_error.is_empty():
		return member_error
	for text_field: String in ["key", "kind", "publication_sha256"]:
		if typeof(record[text_field]) != TYPE_STRING:
			return text_field + " must be a String"
	var against_schema: Dictionary = _SCHEMA_CHECK.check(record, _RECORD_SCHEMA)
	if not against_schema.get("ok", false):
		return str(against_schema.get("message", "record rejected by schema"))
	if str(record["key"]) != expected_key:
		return "record key must equal its map index"
	var kind := str(record["kind"])
	var binding_error := _publication_binding_error(kind, record["publication"], record["semantic_receipt"])
	if not binding_error.is_empty():
		return binding_error
	var receipt_id := str(_receipt_id_for_key(kind, record["semantic_receipt"] as Dictionary))
	if _ledger_key(kind, receipt_id) != expected_key:
		return "key must equal kind + ':' + the kind-specific semantic-receipt id"
	var digest := known_publication_digest
	if digest.is_empty():
		digest = _digest(record["publication"])
	if digest.is_empty() or str(record["publication_sha256"]) != digest:
		return "publication_sha256 must equal the canonical publication digest"
	return ""


func _publication_binding_error(kind: String, publication: Variant, semantic_receipt: Variant) -> String:
	if typeof(publication) != TYPE_DICTIONARY or typeof(semantic_receipt) != TYPE_DICTIONARY:
		return "publication and semantic_receipt must both be dictionaries"
	var expected_keys: Array = PUBLICATION_KEYS[kind]
	var member_error := _mismatched_members(publication as Dictionary, expected_keys)
	if not member_error.is_empty():
		return member_error
	var receipt_member := str(_PUBLICATION_RECEIPT_MEMBER[kind])
	if receipt_member.is_empty():
		if (publication as Dictionary) != (semantic_receipt as Dictionary):
			return "publication must be byte-equal to semantic_receipt"
	elif (publication as Dictionary)[receipt_member] != semantic_receipt:
		return "publication." + receipt_member + " must be byte-equal to semantic_receipt"
	var receipt_id: Variant = _receipt_id_for_key(kind, semantic_receipt as Dictionary)
	if typeof(receipt_id) != TYPE_STRING or str(receipt_id).strip_edges().is_empty():
		return "semantic_receipt does not carry a nonblank id for this kind"
	return ""


func _receipt_id_for_key(kind: String, semantic_receipt: Dictionary) -> Variant:
	var path: Array = _RECEIPT_ID_PATH[kind]
	var cursor: Variant = semantic_receipt
	for segment: Variant in path:
		if typeof(cursor) != TYPE_DICTIONARY or not (cursor as Dictionary).has(str(segment)):
			return null
		cursor = (cursor as Dictionary)[str(segment)]
	return cursor


func _first_missing_capability(candidate: Object) -> String:
	for method_name: String in _REQUIRED_STORAGE_CAPABILITY:
		if not candidate.has_method(method_name):
			return method_name
	return ""


func _mismatched_members(value: Dictionary, expected: Array) -> String:
	if value.size() != expected.size() or not value.has_all(expected):
		return "member set must be exactly " + str(expected)
	return ""


func _empty_document() -> Dictionary:
	return {"records": {}, "schema_version": SCHEMA_VERSION}


static func _ledger_key(kind: String, receipt_id: String) -> String:
	return kind + ":" + receipt_id


func _digest_source(value: Variant) -> String:
	var emitted: Dictionary = _CANON.stringify(value)
	if not emitted.get("ok", false):
		return ""
	return str(emitted["value"])


func _digest(value: Variant) -> String:
	var source := _digest_source(value)
	if source.is_empty():
		return ""
	return source.sha256_text()


func _require_bound(caller: String) -> Dictionary:
	if _storage == null:
		return _rejected(&"publication_ledger_not_configured", "DesktopPublicationLedger.%s called before configure" % caller)
	return {}


func _from_storage_failure(result: Dictionary) -> Dictionary:
	return _rejected(StringName(str(result.get("code", &"publication_ledger_storage_failed"))),
		str(result.get("message", "the storage layer refused the operation")))


func _accepted(payload: Dictionary) -> Dictionary:
	return {"ok": true, "code": &"ok", "value": payload, "receipt": {}}


func _rejected(code: StringName, message: String) -> Dictionary:
	return {"ok": false, "code": code, "message": "DesktopPublicationLedger: " + message, "details": {}}
