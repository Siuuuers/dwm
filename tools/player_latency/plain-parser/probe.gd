extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var inputs := ["", "   ", "\u00a0foo", "\u2002foo", "\t\\Start", "\\ x", "\\\\literal", "first\\\nsecond", "<Empty Text Event>", "Ada: prose", "Ada (smile): hello", "paired\\: punctuation", "前文", "line\rnext", "line\u2028next"]
	var edge_results := []
	for input: String in inputs:
		var event := DialogicTextEvent.new()
		event.from_text(input)
		edge_results.append([event.text, event.character_identifier, event.portrait])
	print("EDGE ", JSON.stringify(edge_results))
	for day in range(1,8):
		var path := "res://dialogic/timelines/authored_week/Day%d.dtl" % day
		var source := FileAccess.get_file_as_string(path)
		var timings := []
		for repeat in range(6):
			var before_count := int(Performance.get_monitor(Performance.OBJECT_COUNT))
			var before_memory := OS.get_static_memory_usage()
			var start := Time.get_ticks_usec()
			var timeline := DialogicTimeline.new()
			timeline.from_text(source)
			timeline.process()
			timings.append(Time.get_ticks_usec()-start)
			if repeat==0:
				print("HELD ",day," ",int(Performance.get_monitor(Performance.OBJECT_COUNT))-before_count," ",OS.get_static_memory_usage()-before_memory)
				var state := []
				for event in timeline.events:
					var row := [event.get_script().resource_path,event.event_node_as_text,event.empty_lines_above,event._translation_id]
					if event is DialogicTextEvent:
						row.append_array([event.text,event.portrait,event.character_identifier,event.character.get_identifier() if event.character else ""])
					state.append(row)
				print("STATE ",day," ",JSON.stringify([state,timeline.text_lines_indexed]).sha256_text())
		print("US ",day," ",JSON.stringify(timings))
	quit()
