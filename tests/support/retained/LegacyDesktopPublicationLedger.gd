extends "res://scripts/infrastructure/save/DesktopPublicationLedger.gd"

const REQUEST_KEYS: Array[String] = [
	"kind", "publication", "publication_sha256", "semantic_receipt",
]

var _profile_enabled := OS.get_environment("DWM_CONSEQUENCE_PROFILE") == "1"


func record_before_emit(request: Dictionary) -> Dictionary:
	var gate := _require_bound("record_before_emit")
	if not gate.is_empty():
		return gate
	var profile := {}
	var tick := 0
	if _profile_enabled:
		tick = Time.get_ticks_usec()
		profile = {"scope": "desktop_publication_ledger",
			"kind": str(request.get("kind", "")), "_started_us": tick}
	var checked := _check_request(request, profile)
	tick = _profile_phase(profile, "request_check_us", tick)
	if not checked.get("ok", false):
		return _profile_result(profile, checked)
	var entry: Dictionary = checked["value"]["entry"]

	var refreshed := _refresh_from_disk()
	tick = _profile_phase(profile, "disk_refresh_us", tick)
	if not refreshed.get("ok", false):
		return _profile_result(profile, refreshed)
	var existing_records: Dictionary = _cached_document.get("records", {})
	if not profile.is_empty():
		profile["records_before"] = existing_records.size()
		tick = Time.get_ticks_usec()
	if existing_records.has(entry["key"]):
		var stored: Dictionary = existing_records[entry["key"]]
		if _digest_source(stored) == _digest_source(entry):
			_profile_phase(profile, "replay_compare_us", tick)
			return _profile_result(profile,
				_accepted({"first_delivery": false}))
		_profile_phase(profile, "replay_compare_us", tick)
		return _profile_result(profile,
			_rejected(&"publication_record_conflict", str(entry["key"])))

	return _profile_result(profile, _commit_new_entry(entry, profile))


func _check_request(request: Dictionary, profile: Dictionary = {}) -> Dictionary:
	if typeof(request) != TYPE_DICTIONARY:
		return _rejected(&"publication_request_invalid", "request must be a dictionary")
	var member_error := _mismatched_members(request, REQUEST_KEYS)
	if not member_error.is_empty():
		return _rejected(&"publication_request_invalid", member_error)
	var kind := str(request.get("kind", ""))
	if not KINDS.has(kind):
		return _rejected(&"publication_request_invalid", "kind is not one of the closed union")
	var publication: Variant = request["publication"]
	var semantic_receipt: Variant = request["semantic_receipt"]
	var binding_error := _publication_binding_error(kind, publication, semantic_receipt)
	if not binding_error.is_empty():
		return _rejected(&"publication_request_invalid", binding_error)
	var digest_started := Time.get_ticks_usec() if not profile.is_empty() else 0
	var digest := _digest(publication)
	_profile_phase(profile, "request_digest_us", digest_started)
	if digest.is_empty():
		return _rejected(&"publication_request_invalid", "publication is not canonically representable")
	if str(request.get("publication_sha256", "")) != digest:
		return _rejected(&"publication_request_invalid", "publication_sha256 does not match the canonical digest")
	var receipt_id := str(_receipt_id_for_key(kind, semantic_receipt as Dictionary))
	return {"ok": true, "value": {"entry": {
		"key": _ledger_key(kind, receipt_id),
		"kind": kind,
		"semantic_receipt": semantic_receipt,
		"publication": publication,
		"publication_sha256": digest,
	}}}


func _commit_new_entry(entry: Dictionary, profile: Dictionary = {}) -> Dictionary:
	var tick := Time.get_ticks_usec() if not profile.is_empty() else 0
	var normalized_entry: Dictionary = _normalize_engine_text(entry.duplicate(true))
	tick = _profile_phase(profile, "entry_normalize_us", tick)
	var candidate_document := _cached_document.duplicate()
	var candidate_records: Dictionary = (_cached_document.get("records", {}) as Dictionary).duplicate()
	candidate_records[normalized_entry["key"]] = normalized_entry
	candidate_document["records"] = candidate_records
	tick = _profile_phase(profile, "candidate_build_us", tick)
	var entry_error := _record_shape_error(normalized_entry, str(normalized_entry["key"]),
		str(normalized_entry["publication_sha256"]))
	tick = _profile_phase(profile, "shape_check_us", tick)
	if not entry_error.is_empty():
		return _rejected(&"publication_ledger_schema_invalid", entry_error)
	var composed := _compose_candidate_text(normalized_entry, profile)
	var body := str(composed.get("text", ""))
	if body.is_empty():
		body = _digest_source(candidate_document)
		tick = _profile_phase(profile, "full_emit_us", tick)
	else:
		tick = _profile_phase(profile, "compose_us", tick)
	if not profile.is_empty():
		profile["emit_path"] = "full" if composed.is_empty() else "composed"
		profile["document_bytes"] = body.to_utf8_buffer().size() + 1
		tick = Time.get_ticks_usec()
	if body.is_empty():
		return _rejected(&"publication_ledger_serialization_failed", "candidate document is not canonicalizable")
	var payload := body + "\n"
	_remember_validated_text(payload, candidate_document)
	tick = _profile_phase(profile, "cache_seed_us", tick)
	var write_result: Dictionary = _storage.call(
		&"write_atomic_reconciled", FIXED_PATH, payload, Callable(self, "_parse_known_storage_witness"), true)
	tick = _profile_phase(profile, "write_atomic_us", tick)
	if not write_result.get("ok", false):
		return _from_storage_failure(write_result)
	var confirmed := _confirm_written_entry(payload, str(write_result.get("text", "")), entry, profile)
	if not confirmed.get("ok", false):
		return confirmed
	_cached_document = candidate_document
	_cached_text = payload
	_adopt_canonical_texts(payload, composed)
	return _accepted({"first_delivery": true})


func _confirm_written_entry(expected_payload: String, durable_text: String, entry: Dictionary,
		profile: Dictionary = {}) -> Dictionary:
	var tick := Time.get_ticks_usec() if not profile.is_empty() else 0
	if durable_text != expected_payload:
		return _rejected(&"publication_record_unverified", "the re-read bytes are not the exact candidate")
	var known: Dictionary = _parse_known_document(expected_payload)
	if not known.get("ok", false):
		return _rejected(&"publication_record_unverified", "the durable record diverges from the candidate")
	var reparsed_entry: Variant = (known["value"] as Dictionary)["records"].get(entry["key"])
	if not _CANON._deep_same(entry, reparsed_entry):
		_profile_phase(profile, "confirmation_us", tick)
		return _rejected(&"publication_record_unverified", "the durable record diverges from the candidate")
	_profile_phase(profile, "confirmation_us", tick)
	return {"ok": true}


static func _profile_phase(profile: Dictionary, phase: String, started_us: int) -> int:
	if profile.is_empty():
		return 0
	var now := Time.get_ticks_usec()
	profile[phase] = now - started_us
	return now


static func _profile_result(profile: Dictionary, result: Dictionary) -> Dictionary:
	if not profile.is_empty():
		profile["elapsed_us"] = Time.get_ticks_usec() - int(profile["_started_us"])
		profile.erase("_started_us")
		profile["ok"] = bool(result.get("ok", false))
		var value: Variant = result.get("value")
		if value is Dictionary:
			profile["first_delivery"] = (value as Dictionary).get("first_delivery", null)
		if not profile["ok"]:
			profile["code"] = str(result.get("code", ""))
		print("DWM_CONSEQUENCE_PROFILE " + JSON.stringify(profile))
	return result


func _compose_candidate_text(normalized_entry: Dictionary, profile: Dictionary) -> Dictionary:
	var cache := _canonical_cache_entry(profile)
	if cache.is_empty():
		return {}
	var encoded_entry: Dictionary = _CANON.stringify(normalized_entry)
	if not encoded_entry.get("ok", false):
		return {}
	var record_texts: Dictionary = (cache["canonical_records"] as Dictionary).duplicate()
	record_texts[str(normalized_entry["key"])] = str(encoded_entry["value"])
	var fields: Dictionary = cache["canonical_fields"]
	var text := _compose_document_text(record_texts, fields)
	if text.is_empty():
		return {}
	return {"text": text, "records": record_texts, "fields": fields}


func _compose_document_text(record_texts: Dictionary, fields: Dictionary) -> String:
	var record_keys: Variant = _canonical_key_order(record_texts.keys())
	if record_keys == null:
		return ""
	var encoded_records := PackedStringArray()
	for record_key: Variant in record_keys as Array:
		var encoded_key: Dictionary = _CANON.stringify(str(record_key))
		if not encoded_key.get("ok", false):
			return ""
		encoded_records.append(str(encoded_key["value"]) + ":" + str(record_texts[record_key]))
	var names: Array = fields.keys()
	names.append("records")
	var ordered: Variant = _canonical_key_order(names)
	if ordered == null:
		return ""
	var parts := PackedStringArray()
	for name_key: Variant in ordered as Array:
		var name := str(name_key)
		var encoded_name: Dictionary = _CANON.stringify(name)
		if not encoded_name.get("ok", false):
			return ""
		var encoded_value := ""
		if name == "records":
			encoded_value = "{" + ",".join(encoded_records) + "}"
		else:
			encoded_value = str(fields.get(name, ""))
		if encoded_value.is_empty():
			return ""
		parts.append(str(encoded_name["value"]) + ":" + encoded_value)
	return "{" + ",".join(parts) + "}"


static func _canonical_key_order(keys: Array) -> Variant:
	for key: Variant in keys:
		var name := str(key)
		for index in range(name.length()):
			var codepoint := name.unicode_at(index)
			if codepoint < 0x20 or codepoint > 0x7E:
				return null
	keys.sort()
	return keys


func _canonical_cache_entry(profile: Dictionary) -> Dictionary:
	if _cached_text.is_empty() or not _validated_text_documents.has(_cached_text):
		return {}
	var known: Dictionary = _validated_text_documents[_cached_text]
	if not is_same(known.get("document"), _cached_document):
		return {}
	if known.has("canonical_records"):
		return known
	var rebuilt := _rebuild_canonical_cache(_cached_document)
	if rebuilt.is_empty():
		return {}
	known["canonical_records"] = rebuilt["records"]
	known["canonical_fields"] = rebuilt["fields"]
	if not profile.is_empty():
		profile["canonical_rebuilt"] = true
	return known


func _rebuild_canonical_cache(document: Dictionary) -> Dictionary:
	var records := {}
	var fields := {}
	for key: Variant in document:
		var name := str(key)
		if name == "records":
			for record_key: Variant in document[name] as Dictionary:
				var encoded_record: Dictionary = _CANON.stringify((document[name] as Dictionary)[record_key])
				if not encoded_record.get("ok", false):
					return {}
				records[str(record_key)] = str(encoded_record["value"])
			continue
		var encoded_field: Dictionary = _CANON.stringify(document[name])
		if not encoded_field.get("ok", false):
			return {}
		fields[name] = str(encoded_field["value"])
	return {"records": records, "fields": fields}


func _adopt_canonical_texts(text: String, composed: Dictionary) -> void:
	if composed.is_empty() or not _validated_text_documents.has(text):
		return
	var known: Dictionary = _validated_text_documents[text]
	known["canonical_records"] = composed["records"]
	known["canonical_fields"] = composed["fields"]


static func _normalize_engine_text(value: Variant) -> Variant:
	return _CANON.normalize_engine_values(value)
