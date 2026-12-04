extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var boot = root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready:
		await process_frame
	var sources := []
	for day in range(1, 8):
		sources.append(FileAccess.get_file_as_string("res://dialogic/timelines/authored_week/Day%d.dtl" % day))
	var fixtures := ["", " multiple spaces", "　Unicode space", "Word", "éclair", "a\nb", "Narrator: Hi", "_: Bye", "Name (red): Hi", "A\\: literal", "\\\\escaped", "<Empty Text Event>", "a\r\nb", "x　"]
	var values := []
	for fixture: String in fixtures:
		var ev := DialogicTextEvent.new()
		ev.from_text(fixture)
		values.append([ev.text,ev.character_identifier,ev.portrait,ev.character.display_name if ev.character else null])
	print("FIXTURES ",JSON.stringify(values).sha256_text())
	for trial in 5:
		var held := []
		var object_start := Performance.get_monitor(Performance.OBJECT_COUNT)
		var memory_start := OS.get_static_memory_usage()
		var texts := 0
		var timings := []
		var proofs := []
		for source: String in sources:
			var start := Time.get_ticks_usec()
			var timeline := DialogicTimeline.new()
			timeline.from_text(source)
			timeline.process()
			timings.append(Time.get_ticks_usec()-start)
			held.append(timeline)
			var events := []
			for event: DialogicEvent in timeline.events:
				var row := [event.get_script().resource_path,event.event_node_as_text]
				if event is DialogicTextEvent:
					texts += 1
					row.append_array([event.text,event.portrait,event.character_identifier,event.get_property_translation_key("text"), event.character.display_name if event.character else null])
				events.append(row)
			proofs.append(JSON.stringify([timeline.text_lines_indexed,events]).sha256_text())
		print("PARSE ",JSON.stringify({"trial":trial,"us":timings,"days":proofs,"text_events":texts,"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)-object_start),"bytes":OS.get_static_memory_usage()-memory_start}))
	await boot.request_quit()
