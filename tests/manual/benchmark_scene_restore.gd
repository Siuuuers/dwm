extends SceneTree

const SESSION := preload("res://scripts/narrative/SoloReadingSession.gd")
const FROZEN := preload("res://scripts/narrative/FrozenPresentationContext.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const OCCURRENCE := "TEST.scene.position"
const ITERATIONS := 20

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var entries := OS.get_cmdline_user_args()
	for entry: String in entries:
		if not _measure(entry):
			push_error("Scene restore failed for " + entry)
			quit(1)
			return
	if entries.is_empty():
		push_error("Pass scene entry IDs after --")
		quit(1)
		return
	await root.get_node("ApplicationBootstrap").request_quit()

func _measure(entry: String) -> bool:
	var session := SESSION.new()
	if not session.configure_scene().ok or not session.begin_scene(OCCURRENCE).ok: return false
	var frame := FROZEN.build_scene_frame(entry, OCCURRENCE)
	if not frame.ok: return false
	var start := Time.get_ticks_usec()
	if not session._ensure_scene_programme(entry).ok: return false
	var prepare_us := Time.get_ticks_usec() - start
	var nodes: Array = session._scene_programmes[entry].nodes
	var index := 0
	while index < nodes.size() and nodes[index].kind != "caption": index += 1
	if index == nodes.size() or not session.admit_scene(entry, frame.value, index).ok: return false
	var allocated: Dictionary = session.ledger.allocate_publication(OCCURRENCE, entry, OCCURRENCE)
	if not allocated.ok: return false
	var line: String = nodes[index].line_id
	if not session.ledger.publish_line(OCCURRENCE, allocated.value, entry, line, OCCURRENCE).ok: return false
	var captured := session.capture({"line_id": line, "publication_id": allocated.value})
	if not captured.ok: return false
	var projected := session._project_player_reading(captured.value)
	if not projected.ok: return false
	var saved: Dictionary = projected.value
	var digest := WRITER.sha256(saved)
	if digest.is_empty(): return false
	print("entry=%s nodes=%d prepare_us=%d sha256=%s iterations=%d" % [
		entry, nodes.size(), prepare_us, digest, ITERATIONS])
	for sample in 24:
		start = Time.get_ticks_usec()
		for i in ITERATIONS:
			var target := SESSION.new()
			if not target.configure_scene().ok or not target.restore_player(saved, entry).ok: return false
			if target.scene_index != index: return false
		print("sample=%d restore_us=%d" % [sample, Time.get_ticks_usec() - start])
	return WRITER.sha256(saved) == digest
