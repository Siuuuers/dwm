extends RefCounted

const LEDGER := preload("res://scripts/profile/CaptionWitnessLedger.gd")
const DISK_VERSION := 13
const PROFILE_VERSION := 10

static func encode(profile: Dictionary) -> Dictionary:
	if typeof(profile.get("schema_version")) != TYPE_INT or profile.schema_version != PROFILE_VERSION:
		return {"ok": false, "code": &"unsupported_profile_schema", "path": "schema_version"}
	var checked := preload("res://scripts/profile/ProfileSchema.gd").check(profile)
	if not checked.ok: return checked
	return _encode_validated(profile)


static func _encode_validated(profile: Dictionary, previous: Dictionary = {}, visit_cache: Dictionary = {}) -> Dictionary:
	var ledger: Dictionary = profile.witnessed_caption_variants
	if ledger.is_empty(): return {"ok": true, "value": profile}
	var visits: Array = profile.visited_line_ids
	var grouped := _group_visits(visits, visit_cache)
	# Grouping clears the cache when visit order or identity changes.
	var packed: Dictionary
	if is_same(visit_cache.get("ledger"), ledger):
		packed = visit_cache.packed
	else:
		packed = _pack_witnesses(ledger, visits, previous)
		if visits.is_read_only() and ledger.is_read_only() and packed.extra.is_empty():
			preload("res://scripts/domain/ReadOnlyData.gd").freeze(packed)
			visit_cache.ledger = ledger
			visit_cache.packed = packed
	return {"ok": true, "value": profile.merged({"schema_version": 12 if is_same(grouped, visits) else DISK_VERSION,
		"visited_line_ids": grouped, "witnessed_caption_variants": packed}, true)}


static func _pack_witnesses(ledger: Dictionary, visits: Array, previous: Dictionary) -> Dictionary:
	if previous.get("compact", false) and previous.disk.schema_version in [12, DISK_VERSION] \
			and is_same(previous.expanded.witnessed_caption_variants, ledger) and is_same(previous.expanded.visited_line_ids, visits):
		var prior: Dictionary = previous.disk.witnessed_caption_variants
		if prior.extra.is_empty() and prior.has("standard") == (ledger.size() * 2 < visits.size()):
			return prior
	var ids: Array = ledger.keys()
	ids.sort()
	var standard := {}
	var extra := []
	for id: String in ids:
		var beat: Dictionary = ledger[id]
		if _short_form(beat) and beat.owning_entry_id == _line_owner(beat.line_id):
			standard[beat.line_id] = true
		else:
			extra.append([beat.line_id, beat.owning_entry_id, beat.beat_id, beat.presentation_signature])
	var list_standard: bool = standard.size() * 2 < visits.size()
	var listed := []
	for line: String in visits:
		if standard.has(line) == list_standard: listed.append(line)
	var packed := {"extra": extra, "sha256": "".join(ids).sha256_text()}
	packed["standard" if list_standard else "without_standard"] = listed
	return packed


static func _group_visits(visits: Array, cache: Dictionary) -> Array:
	if is_same(cache.get("visits"), visits): return cache.grouped
	cache.clear()
	var result := []
	var start := 0
	while start < visits.size():
		var first: String = visits[start]
		var prefix := first.left(first.rfind(".") + 1)
		var end := start + 1
		if not prefix.is_empty() and not first.contains("|"):
			while end < visits.size():
				var line: String = visits[end]
				if not line.begins_with(prefix) or line.rfind(".") != prefix.length() - 1 or line.contains("|"): break
				end += 1
		if (end - start - 1) * prefix.length() > 5:
			if result.is_empty() and start > 0: result = visits.slice(0, start)
			var suffixes := PackedStringArray()
			for i in range(start, end): suffixes.append(visits[i].substr(prefix.length()))
			result.append([prefix, "|".join(suffixes)])
		elif not result.is_empty():
			for i in range(start, end): result.append(visits[i])
		start = end
	if result.is_empty(): result = visits
	if visits.is_read_only():
		cache.visits = visits
		cache.grouped = result
	return result


static func _line_owner(line: String) -> String:
	var end := line.rfind(".")
	return line.substr(5, end - 5) if end > 5 and line.begins_with("line.") else ""


static func decode(raw: Dictionary) -> Dictionary:
	return _decode_with_history(raw, {})


static func _decode_with_history(raw: Dictionary, previous: Dictionary) -> Dictionary:
	if typeof(raw.get("schema_version")) != TYPE_INT: return {"ok": true, "value": raw}
	if raw.schema_version == 11: return _decode_v11(raw)
	if raw.schema_version not in [12, DISK_VERSION]: return {"ok": true, "value": raw}
	var packed: Variant = raw.get("witnessed_caption_variants")
	if not packed is Dictionary or packed.size() != 3 \
			or not packed.get("extra") is Array or not packed.get("sha256") is String or not raw.get("visited_line_ids") is Array:
		return _invalid()
	var visits: Array = raw.visited_line_ids
	if packed.extra.is_empty() and previous.get("compact", false) and previous.disk.schema_version == raw.schema_version \
			and previous.disk.witnessed_caption_variants == packed and previous.disk.visited_line_ids == visits:
		return _expanded(raw, previous.expanded.visited_line_ids, previous.expanded.witnessed_caption_variants)
	if raw.schema_version == DISK_VERSION:
		visits = []
		for item: Variant in raw.visited_line_ids:
			if item is String:
				visits.append(item)
				continue
			if not item is Array or item.size() != 2 or not item[0] is String or not item[0].ends_with(".") \
					or not item[1] is String or not item[1].contains("|"):
				return _invalid()
			for suffix: String in item[1].split("|"):
				visits.append(item[0] + suffix)
	var list_standard: bool = packed.has("standard")
	var listed: Variant = packed.get("standard" if list_standard else "without_standard")
	if not listed is Array: return _invalid()
	var ledger := {}
	var next_listed := 0
	for line: Variant in visits:
		if not line is String: return _invalid()
		var marked: bool = next_listed < listed.size() and is_same(listed[next_listed], line)
		if marked: next_listed += 1
		if marked != list_standard: continue
		var owner := _line_owner(line)
		if owner.strip_edges().is_empty(): return _invalid()
		var beat_id: String = "beat." + line
		var beat := {"owning_entry_id": owner, "line_id": line, "beat_id": beat_id,
			"presentation_signature": {"content_revision": "1", "variant_id": beat_id}}
		var witness_id := LEDGER._revision_one_id(beat)
		if witness_id.is_empty(): return _invalid()
		ledger[witness_id] = beat
	if next_listed != listed.size(): return _invalid()
	var last_extra := ""
	for row: Variant in packed.extra:
		if not row is Array or row.size() != 4: return _invalid()
		var beat := {"line_id": row[0], "owning_entry_id": row[1], "beat_id": row[2], "presentation_signature": row[3]}
		var id := LEDGER.witness_id(beat)
		if id.is_empty() or (_short_form(beat) and beat.owning_entry_id == _line_owner(beat.line_id)): return _invalid()
		if id <= last_extra: return _invalid()
		last_extra = id
		ledger[id] = beat
	var ids := ledger.keys()
	ids.sort()
	if ledger.is_empty() or "".join(ids).sha256_text() != packed.sha256: return _invalid()
	return _expanded(raw, visits, ledger)


static func _expanded(raw: Dictionary, visits: Array, ledger: Dictionary) -> Dictionary:
	return {"ok": true, "value": raw.merged({"schema_version": PROFILE_VERSION, "visited_line_ids": visits, "witnessed_caption_variants": ledger}, true)}


static func _decode_v11(raw: Dictionary) -> Dictionary:
	var packed: Variant = raw.get("witnessed_caption_variants")
	if not packed is Dictionary or packed.size() != 2 or not packed.get("rows") is Array \
			or packed.rows.is_empty() or not packed.get("sha256") is String:
		return _invalid()
	var ledger := {}
	var ids := PackedStringArray()
	for row: Variant in packed.rows:
		if not row is Array or row.size() not in [2, 4] or not row[1] is String:
			return _invalid()
		var beat_id: Variant = "beat." + row[1] if row.size() == 2 else row[2]
		var signature: Variant = {"content_revision": "1", "variant_id": beat_id} if row.size() == 2 else row[3]
		var beat := {"owning_entry_id": row[0], "line_id": row[1], "beat_id": beat_id, "presentation_signature": signature}
		var id := LEDGER.witness_id(beat)
		if id.is_empty() or (row.size() == 4 and _short_form(beat)): return _invalid()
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
