extends SceneTree

const MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")
const ADAPTER := preload("res://scripts/narrative/DialogicRuntimeAdapter.gd")
const SESSION := preload("res://scripts/narrative/SoloReadingSession.gd")
const FROZEN := preload("res://scripts/narrative/FrozenPresentationContext.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const OCCURRENCE := "TEST.scene.position"
const ITERATIONS := 20

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var entries := OS.get_cmdline_user_args()
	if entries.is_empty():
		push_error("Pass scene entry IDs, --parse-all, --compile-first, --compile-all, --compile-indexed or --verify-all after --")
		quit(1)
		return
	if entries == PackedStringArray(["--parse-all"]):
		if not _parse_all():
			push_error("Scene parsing failed")
			quit(1)
			return
	elif entries.size() == 1 and entries[0] in ["--compile-first", "--compile-all", "--compile-indexed", "--verify-all"]:
		if not _compile_entries(entries[0]):
			push_error("Scene compilation or replay failed")
			quit(1)
			return
	else:
		for entry: String in entries:
			if not _measure(entry):
				push_error("Scene restore failed for " + entry)
				quit(1)
				return
	await root.get_node("ApplicationBootstrap").request_quit()

func _parse_all() -> bool:
	var selected := MANIFEST.scene_contract_tables()
	if not selected.ok: return false
	var sources := {}
	for entry: Dictionary in selected.bundle.entry_manifest.entries:
		var path: String = entry.locators.en.path
		if sources.has(path): continue
		var source := DialogicTimelineFormatLoader.source_text(FileAccess.get_file_as_bytes(path))
		if source.is_empty(): return false
		sources[path] = source
	if sources.is_empty(): return false
	var inputs := sources.values()
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	var count := 0
	for source: String in inputs:
		var timeline := ADAPTER._parse_scene_programme_source(source)
		if timeline.events.is_empty(): return false
		hash.update(var_to_bytes([timeline.indent_format, timeline.text_lines_indexed]))
		for event: DialogicEvent in timeline.events:
			hash.update(var_to_bytes([event.get_script().resource_path, event.event_node_as_text,
				event._store_as_string(), event._translation_id, event.empty_lines_above]))
		count += timeline.events.size()
	print("sources=%d events=%d sha256=%s" % [inputs.size(), count, hash.finish().hex_encode()])
	for iteration in ITERATIONS:
		var start := Time.get_ticks_usec()
		var actual := _parse_sources(inputs)
		var elapsed := Time.get_ticks_usec() - start
		if actual != count: return false
		print("sample=%d parse_us=%d" % [iteration, elapsed])
	return true

func _parse_sources(inputs: Array) -> int:
	var count := 0
	for source: String in inputs:
		count += ADAPTER._parse_scene_programme_source(source).events.size()
	return count

func _compile_entries(mode: String) -> bool:
	var selected := MANIFEST.scene_contract_tables()
	if not selected.ok: return false
	var entries: Array = selected.bundle.entry_manifest.entries
	if mode == "--compile-first":
		var first_by_path := {}
		for entry: Dictionary in entries:
			var path: String = entry.locators.en.path
			if not first_by_path.has(path):
				first_by_path[path] = entry
		entries = first_by_path.values()
	if entries.is_empty(): return false
	var compiled := {}
	var before := OS.get_static_memory_usage()
	var start := Time.get_ticks_usec()
	for entry: Dictionary in entries:
		var id: String = entry.entry_id
		var result := ADAPTER.compile_runtime_scene_programme(entry.locators.en.path, id, selected.value.entries[id].markers)
		if not result.ok: return false
		compiled[id] = result
	var elapsed := Time.get_ticks_usec() - start
	var retained := OS.get_static_memory_usage() - before
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	for entry: Dictionary in entries:
		var id: String = entry.entry_id
		var replay := ADAPTER.compile_runtime_scene_programme(entry.locators.en.path, id, selected.value.entries[id].markers)
		if not is_same(replay, compiled[id]): return false
		var data: Dictionary = replay.value
		hash.update(var_to_bytes([id, data.events, data.nodes, data.label_nodes, data.native_indices,
			data.text_by_line, data.thoughts, data.content_sha256, data.program_sha256]))
	print("entries=%d compile_us=%d retained_bytes=%d sha256=%s" % [
		entries.size(), elapsed, retained, hash.finish().hex_encode()])
	if mode == "--compile-indexed":
		return _measure_indexed(entries, selected.value.entries, compiled)
	if mode != "--verify-all": return true
	for sample in 12:
		var begin := Time.get_ticks_usec()
		for entry: Dictionary in entries:
			var id: String = entry.entry_id
			var again := ADAPTER.compile_scene_programme(entry.locators.en.path, id,
				selected.value.entries.keys(), selected.value.entries[id].markers)
			if not is_same(again, compiled[id]): return false
		print("sample=%d verify_us=%d" % [sample, Time.get_ticks_usec() - begin])
	return true

func _measure_indexed(entries: Array, programmes: Dictionary, compiled: Dictionary) -> bool:
	var sources := {}
	var labels := programmes.keys()
	var inputs: Array[Array] = []
	var expected := []
	for entry: Dictionary in entries:
		var path: String = entry.locators.en.path
		if not sources.has(path):
			var text := DialogicTimelineFormatLoader.source_text(FileAccess.get_file_as_bytes(path))
			if text.is_empty(): return false
			sources[path] = ADAPTER._index_scene_programme_source(text)
		var id: String = entry.entry_id
		inputs.append([sources[path], id, programmes[id].markers])
		expected.append(compiled[id])
	for sample in ITERATIONS:
		var results := []
		var begin := Time.get_ticks_usec()
		for row: Array in inputs:
			results.append(ADAPTER._compile_scene_programme_timeline(row[0], row[1], labels, row[2]))
		var elapsed := Time.get_ticks_usec() - begin
		if results != expected: return false
		print("sample=%d indexed_us=%d" % [sample, elapsed])
	return true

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
