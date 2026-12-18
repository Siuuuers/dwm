extends SceneTree

const PROFILE := preload("res://scripts/profile/ProfileFile.gd")
const LEDGER := preload("res://scripts/profile/CaptionWitnessLedger.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")


class SavedProfile extends RefCounted:
	var text: String

	func reconcile(_path: String, validator: Callable) -> Dictionary:
		var result: Dictionary = validator.call(text)
		result.exists = true
		return result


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
	if OS.get_cmdline_user_args().has("--restore"):
		var manager := preload("res://autoload/ProfileManager.gd").new()
		var passed := _restore(manager, encoded.value, profile)
		manager.free()
		return passed
	for sample in 19:
		var start := Time.get_ticks_usec()
		var packed := PROFILE._encode_validated(profile)
		var middle := Time.get_ticks_usec()
		var restored := PROFILE.decode(encoded.value)
		var end := Time.get_ticks_usec()
		if packed != encoded or not restored.ok or restored.value != profile: return false
		print("sample=", sample, " pack_us=", middle - start, " unpack_us=", end - middle)
	return true


func _restore(manager: Node, disk: Dictionary, expected: Dictionary) -> bool:
	var storage := SavedProfile.new()
	storage.text = WRITER.stringify(disk).value
	if not manager.initialize(storage).ok or manager.get_profile_snapshot() != expected: return false
	var participant := preload("res://scripts/application/restore/ProfileRestoreParticipant.gd").new(manager)
	for sample in 19:
		var start := Time.get_ticks_usec()
		var ready := participant.prepare_current()
		if not ready.ok: return false
		var captured := participant.capture()
		if not captured.ok: return false
		var middle := Time.get_ticks_usec()
		if not participant.apply_silent(ready.value.profile_plan).ok: return false
		if not participant.rollback_silent(captured.value).ok: return false
		var end := Time.get_ticks_usec()
		if manager.get_profile_snapshot() != expected: return false
		print("sample=", sample, " prepare_capture_us=", middle - start, " apply_rollback_us=", end - middle)
	return true
