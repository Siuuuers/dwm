extends SceneTree

const HISTORY := preload("res://scripts/narrative/SceneReadingHistory.gd")
const SESSION := preload("res://scripts/narrative/SoloReadingSession.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var boot = root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready:
		await process_frame
	var session := SESSION.new()
	if not session.configure_scene().ok: quit(2);return
	var indexed := OS.get_environment("HISTORY_VERSION") == "index"
	var projector = HISTORY.new()
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var ok := 0
	var failed := 0
	var cases := []
	for entry: Dictionary in session._scene_bundle.caption_registry.entries:
		var first: String = entry.lines[0].line_id
		var previous := first
		for row: Dictionary in entry.lines:
			for start: String in [first,previous,row.line_id]:
				cases.append([start,row.line_id])
			previous = row.line_id
	cases.append(["missing","missing"])
	for item: Array in cases:
		var sections := [{"checkpoint_id":item[0],"last_line_id":item[1]}]
		var args := [sections,session._caption_variants_by_line,session._scene_tables,session._history_programme] if indexed else [session._scene_bundle,sections,session._history_programme]
		var result: Dictionary = projector.callv("project_blocks",args)
		if result.ok: ok+=1
		else: failed+=1
		digest.update(JSON.stringify([item,result]).to_utf8_buffer())
	print("CATALOGUE ",JSON.stringify({"digest":digest.finish().hex_encode(),"ok":ok,"rejected":failed,"cases":cases.size()}))
	await boot.request_quit()
