extends SceneTree

const PROFILE := preload("res://scripts/profile/ProfileFile.gd")
const LEDGER := preload("res://scripts/profile/CaptionWitnessLedger.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _measure():
		push_error("Caption identity mismatch")
		quit(1)
		return
	await root.get_node("ApplicationBootstrap").request_quit()


func _measure() -> bool:
	var selected := MANIFEST.scene_contract_tables()
	if not selected.ok: return false
	var ledger := {}
	var visits := []
	for entry: Dictionary in selected.bundle.caption_registry.entries:
		for line: Dictionary in entry.lines:
			var beat := {"beat_id": line.beat_id, "line_id": line.line_id, "owning_entry_id": entry.entry_id,
				"presentation_signature": {"content_revision": line.revision, "variant_id": line.beat_id}}
			var key := WRITER.sha256(beat)
			if key.is_empty() or key != LEDGER.witness_id(beat) or ledger.has(key): return false
			ledger[key] = beat
			visits.append(line.line_id)
	if ledger.is_empty(): return false
	print("captions=", ledger.size(), " digest=", "".join(ledger.keys()).sha256_text())
	var profile := preload("res://scripts/profile/ProfileSchema.gd").make_defaults()
	profile.visited_line_ids = visits
	profile.witnessed_caption_variants = ledger
	var encoded := PROFILE.encode(profile)
	if not encoded.ok: return false
	print("packed=", WRITER.sha256(encoded.value))
	for sample in 19:
		var start := Time.get_ticks_usec()
		var packed := PROFILE._encode_validated(profile)
		var middle := Time.get_ticks_usec()
		var restored := PROFILE.decode(encoded.value)
		var end := Time.get_ticks_usec()
		if packed != encoded or not restored.ok or restored.value != profile: return false
		print("sample=", sample, " pack_us=", middle - start, " unpack_us=", end - middle)
	return true
