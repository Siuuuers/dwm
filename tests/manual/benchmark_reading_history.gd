extends SceneTree

const SESSION := preload("res://scripts/narrative/SoloReadingSession.gd")
const FROZEN := preload("res://scripts/narrative/FrozenPresentationContext.gd")
const STORY := preload("res://scripts/localization/StoryLocalization.gd")
const ENTRY := "Day6"
const OCCURRENCE := "TEST.history.projection"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _measure():
		push_error("History projection failed")
		quit(1)
		return
	await root.get_node("ApplicationBootstrap").request_quit()


func _measure() -> bool:
	var session := SESSION.new()
	if not session.configure_scene().ok or not session.begin_scene(OCCURRENCE).ok: return false
	var frame := FROZEN.build_scene_frame(ENTRY, OCCURRENCE)
	if not frame.ok or not session._ensure_scene_programme(ENTRY).ok: return false
	var nodes: Array = session._scene_programmes[ENTRY].nodes
	var last := nodes.size() - 1
	while last >= 0 and nodes[last].kind != "caption": last -= 1
	if last < 17 or not session.admit_scene(ENTRY, frame.value, last).ok: return false
	var allocated: Dictionary = session.ledger.allocate_publication(OCCURRENCE, ENTRY, OCCURRENCE)
	var line: String = nodes[last].line_id
	if not allocated.ok or not session.ledger.publish_line(OCCURRENCE, allocated.value, ENTRY, line, OCCURRENCE).ok:
		return false
	var frontier := {"line_id": line, "publication_id": allocated.value}
	for start: int in [last, last - 17, 0]:
		if nodes[start].kind != "caption": return false
		session.player_progress = {"history_sections": [{"checkpoint_id": nodes[start].line_id, "last_line_id": line}]}
		var iterations := 1000 if start == last else (150 if start > 0 else 25)
		for locale: String in ["en", "ja"]:
			var secondary := "" if locale == "en" else "en"
			var reference := PackedByteArray()
			for sample in 11:
				var result: Dictionary
				var tick := Time.get_ticks_usec()
				for i in iterations:
					result = STORY.localize_caption_rows(session.project_scene_day_history(frontier), locale, secondary)
				var elapsed := Time.get_ticks_usec() - tick
				if not result.ok or result.value.captions.back().publication_id != allocated.value: return false
				var encoded := var_to_bytes(result)
				if sample == 0:
					reference = encoded
					var hash := HashingContext.new()
					hash.start(HashingContext.HASH_SHA256)
					hash.update(encoded)
					print("HISTORY ", start, " ", locale, " ", result.value.captions.size(), " ", hash.finish().hex_encode())
				elif encoded != reference: return false
				print("TIME ", start, " ", locale, " ", sample, " ", iterations, " ", elapsed)
	return true
