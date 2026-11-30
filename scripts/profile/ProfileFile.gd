extends RefCounted
## Disk schema 11 stores exact caption witnesses as rows. The in-memory Profile remains schema 10.

const LEDGER := preload("res://scripts/profile/CaptionWitnessLedger.gd")
const DISK_VERSION := 11
const PROFILE_VERSION := 10


static func encode(profile: Dictionary) -> Dictionary:
	if typeof(profile.get("schema_version")) != TYPE_INT or profile.schema_version != PROFILE_VERSION:
		return {"ok": false, "code": &"unsupported_profile_schema", "path": "schema_version"}
	var checked := LEDGER.validate(profile.get("witnessed_caption_variants"))
	if not checked.ok: return checked
	return _encode_validated(profile)


static func _encode_validated(profile: Dictionary) -> Dictionary:
	var ledger: Dictionary = profile.witnessed_caption_variants
	if ledger.is_empty(): return {"ok": true, "value": profile}
	var ids: Array = ledger.keys()
	ids.sort()
	var rows := []
	for id: String in ids:
		var beat: Dictionary = ledger[id]
		var row := [beat.owning_entry_id, beat.line_id]
		if not _short_form(beat):
			row.append(beat.beat_id)
			row.append(beat.presentation_signature)
		rows.append(row)
	return {"ok": true, "value": profile.merged({"schema_version": DISK_VERSION,
		"witnessed_caption_variants": {"rows": rows, "sha256": "".join(ids).sha256_text()}}, true)}


static func decode(raw: Dictionary) -> Dictionary:
	if typeof(raw.get("schema_version")) != TYPE_INT or raw.schema_version != DISK_VERSION:
		return {"ok": true, "value": raw} # The Profile schema validates legacy input.
	var packed: Variant = raw.get("witnessed_caption_variants")
	if not packed is Dictionary or packed.size() != 2 or not packed.get("rows") is Array \
			or packed.rows.is_empty() or not packed.get("sha256") is String:
		return _invalid()
	var ledger := {}
	var ids := PackedStringArray()
	for row: Variant in packed.rows:
		if not row is Array or row.size() not in [2, 4] or not row[1] is String:
			return _invalid()
		var beat_id: Variant = "beat." + str(row[1]) if row.size() == 2 else row[2]
		var signature: Variant = {"content_revision": "1", "variant_id": beat_id} if row.size() == 2 else row[3]
		var beat := {"owning_entry_id": row[0], "line_id": row[1], "beat_id": beat_id, "presentation_signature": signature}
		var described := LEDGER.describe(beat)
		if not described.ok or (row.size() == 4 and _short_form(beat)): return _invalid()
		var id: String = described.value.witness_id
		if not ids.is_empty() and id <= ids[-1]: return _invalid()
		ledger[id] = beat
		ids.append(id)
	if "".join(ids).sha256_text() != packed.sha256: return _invalid()
	return {"ok": true, "value": raw.merged({"schema_version": PROFILE_VERSION, "witnessed_caption_variants": ledger}, true)}


static func _short_form(beat: Dictionary) -> bool:
	return beat.beat_id == "beat." + str(beat.line_id) \
		and beat.presentation_signature == {"content_revision": "1", "variant_id": beat.beat_id}


static func _invalid() -> Dictionary:
	return {"ok": false, "code": &"invalid_caption_witness_ledger", "path": "witnessed_caption_variants"}
