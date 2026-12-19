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
	if OS.get_cmdline_user_args().has("--historical-tail"):
		var last: String = ledger.keys().back()
		var archived: Dictionary = ledger[last].duplicate(true)
		ledger.erase(last)
		archived.presentation_signature.content_revision = "archived"
		var archived_id := WRITER.sha256(archived)
		if archived_id.is_empty() or archived_id != LEDGER.witness_id(archived) or ledger.has(archived_id): return false
		ledger[archived_id] = archived
	print("captions=", ledger.size(), " digest=", "".join(ledger.keys()).sha256_text())
	if OS.get_cmdline_user_args().has("--query"):
		var reader := preload("res://autoload/ProfileManager.gd").new()
		reader._profile = {"witnessed_caption_variants": ledger}
		reader._initialized = true
		var matched := _measure_query(reader, ledger)
		reader.free()
		return matched
	var profile := preload("res://scripts/profile/ProfileSchema.gd").make_defaults()
	if OS.get_cmdline_user_args().has("--stage"):
		var beats: Array[Dictionary] = []
		beats.assign(ledger.values().slice(0, 128))
		return _measure_stage(beats, profile)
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

func _measure_stage(beats: Array[Dictionary], profile: Dictionary) -> bool:
	var storage := SavedProfile.new()
	storage.text = WRITER.stringify(PROFILE.encode(profile).value).value
	var catalogue := preload("res://scripts/narrative/DialogueLibraryCatalogue.gd")
	if not catalogue.ensure_loaded().ok: return false
	var entries := []
	for beat: Dictionary in beats:
		entries.append({"kind": "caption", "beat": beat, "text": {"en": "test"}})
	var passage := {"id": "TEST.stage", "title": {"en": "test"}, "entries": entries}
	for populated in [false, true]:
		if populated and not catalogue.configure([passage], beats, {passage.id: true}).ok: return false
		for sample in 19:
			var manager := preload("res://autoload/ProfileManager.gd").new()
			var ok: bool = manager.initialize(storage).ok and _stage_sample(manager, beats, passage.id, populated, sample)
			manager.free()
			if not ok: return false
	return true


func _stage_sample(manager: Node, beats: Array[Dictionary], checkpoint: String, populated: bool, sample: int) -> bool:
	var batch := beats.duplicate(true)
	var single: Array[Dictionary] = [batch[0]]
	var start := Time.get_ticks_usec()
	if not manager.stage_caption_history(batch, checkpoint).ok: return false
	var fresh := Time.get_ticks_usec() - start
	var prior: Dictionary = manager.get_profile_snapshot()
	if prior.witnessed_caption_variants.size() != batch.size(): return false
	if prior.dialogue_library.witnesses.size() != (batch.size() if populated else 0): return false
	start = Time.get_ticks_usec()
	for i in 4:
		if not manager.stage_caption_history(batch, checkpoint).unchanged: return false
	var repeated := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	for i in 128:
		if not manager.stage_caption_history(single, checkpoint).unchanged: return false
	var one := Time.get_ticks_usec() - start
	if prior != manager.get_profile_snapshot(): return false
	print("sample=%d fresh=%d repeated=%d single=%d populated=%s" % [sample, fresh, repeated, one, populated])
	return true


func _measure_query(reader: Node, ledger: Dictionary) -> bool:
	var beats: Array[Dictionary] = []
	beats.assign(ledger.values().duplicate(true))
	if beats.size() < 2: return false
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(beats)
	for sample in 19:
		var start := Time.get_ticks_usec()
		for i in 1000:
			if not reader.is_caption_variant_witnessed(beats[0]): return false
		var middle := Time.get_ticks_usec()
		for i in 1000:
			if not reader.is_caption_variant_witnessed(beats[i % 2]): return false
		var rotating := Time.get_ticks_usec()
		for beat: Dictionary in beats:
			if not reader.is_caption_variant_witnessed(beat): return false
		print("sample=", sample, " single=", middle - start, " pair=", rotating - middle,
			" rotating=", Time.get_ticks_usec() - rotating)
	return true
