extends SceneTree
const READING=preload("res://scripts/narrative/SoloReadingSession.gd")
const JSON_TYPES=preload("res://scripts/validation/CanonicalJsonWriter.gd")

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var boot=root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready:await process_frame
	var doc=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("DWM_RECEIPT_INPUT")))
	var reading_script:Script=READING
	var compact:Dictionary=JSON_TYPES.normalize_engine_values(doc.current_snapshot.snapshot.narrative_checkpoint,true)
	var expanded:=READING.expanded_checkpoint_view(compact)
	if not expanded.ok: print("INVALID_FIXTURE ",expanded);quit(1);return
	for format:String in ["compact","expanded"]:
		var original:Dictionary=compact if format=="compact" else expanded.value
		var variants:Dictionary={"original":original}
		for key in original:
			var omitted:=original.duplicate(true)
			omitted.erase(key)
			variants["missing."+key]=omitted
		for key in original.reading_session:
			var omitted:=original.duplicate(true)
			omitted.reading_session.erase(key)
			# Projection takes an owner-produced schema 5 record, including its ledger.
			# Exercise malformed compact records through the public restore path instead.
			if format=="compact": variants["reading.missing."+key]=omitted
		for key in ["entry_id","occurrence_id","position_id","publication_serial","boundary"]:
			var invalid:=original.duplicate(true)
			invalid.reading_session[key]=-1 if key=="publication_serial" else "unknown"
			if format=="compact":variants["reading.changed."+key]=invalid
		for sample:String in variants:
			for operation:String in ["player_checkpoint_view","expanded_checkpoint_view","normalize_player_checkpoint"]:
				if format=="expanded" and sample!="original":continue
				var result:Dictionary=reading_script.call(operation,variants[sample])
				# A new in-memory session has process-local identity. Compare its captured checkpoint instead.
				result.erase("session")
				print("CASE ",JSON.stringify([format,sample,operation,result.ok,JSON.stringify(result).sha256_text()]))
	for operation:String in ["player_checkpoint_view","expanded_checkpoint_view","normalize_player_checkpoint"]:
		var samples:=[]
		for batch in range(9):
			var start:=Time.get_ticks_usec()
			for rep in range(32):
				var result:Dictionary=reading_script.call(operation,compact)
				if not result.ok:quit(2);return
			samples.append((Time.get_ticks_usec()-start)/32.0)
		print("MICRO ",JSON.stringify({"operation":operation,"us":samples}))
	await boot.request_quit()
