extends SceneTree

const JOURNAL := preload("res://scripts/infrastructure/save/CheckpointJournal.gd")
const SNAPSHOT := preload("res://scripts/domain/run/RunSnapshotSchema.gd")
const STRICT := preload("res://scripts/validation/StrictJson.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths := OS.get_cmdline_user_args()
	if paths.is_empty():
		push_error("Pass one or more save file paths after --")
		quit(1)
		return
	for path: String in paths:
		if not _measure(path):
			push_error("Checkpoint comparison failed for " + path)
			quit(1)
			return
	await root.get_node("ApplicationBootstrap").request_quit()

func _measure(path: String) -> bool:
	var parsed := STRICT.parse_object(FileAccess.get_file_as_string(path), true)
	if not parsed.ok or not parsed.value.get("current_snapshot") is Dictionary: return false
	var current: Dictionary = parsed.value.current_snapshot
	var snapshot: Dictionary = current.snapshot
	var backup := {"current": current, "earlier": [], "next_sequence": snapshot.checkpoint_sequence + 1,
		"run_id": snapshot.run_id}
	var expected := WRITER.sha256(backup)
	var bundle_hash := WRITER.sha256(current)
	if expected.is_empty() or bundle_hash.is_empty(): return false
	var journal := JOURNAL.new()
	var count := maxi(1, 160000 / var_to_bytes(current).size())
	print("input_sha256=", FileAccess.get_sha256(path), " iterations=", count)
	for sample in 25:
		var start := Time.get_ticks_usec()
		for i in count:
			if not journal.restore_state(backup).ok or journal.state_hash() != expected: return false
		var state_us := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in count:
			if not journal.restore_state(backup).ok or journal.current_bundle_hash() != bundle_hash: return false
		var bundle_us := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in count:
			if not SNAPSHOT.validate_primitive_tree(snapshot).ok: return false
		var primitive_us := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in count:
			SNAPSHOT._normalize_integral_floats(snapshot)
		var normalize_us := Time.get_ticks_usec() - start
		print("sample=%d state_us=%d bundle_us=%d primitive_us=%d normalize_us=%d" % [
			sample, state_us, bundle_us, primitive_us, normalize_us])
	return true
