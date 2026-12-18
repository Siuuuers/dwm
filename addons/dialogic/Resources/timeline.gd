@tool
@icon("uid://j7ym07anlusi")
extends "res://addons/dialogic/Resources/dialogic_identifiable_resource.gd"
class_name DialogicTimeline

## Resource that defines a list of events.
## It can store them as text and load them from text too.


var events: Array = []
var events_processed := false
var text_lines_indexed := {}
var indent_format := "\t"


func _get_extension() -> String:
	return "dtl"


func _get_resource_name() -> String:
	return "DialogicTimeline"


## Helper method
func get_event(index:int) -> Variant:
	if index >= len(events):
		return null
	return events[index]


## Parses the lines as seperate events and insert them in an array,
## so they can be converted to DialogicEvent's when processed later
func from_text(text:String) -> void:
	events = text.split('\n', true)
	events_processed = false

	## Take an initial guess about the indentation format
	## because the text editor needs it but doesn't call _process()
	indent_format = ""
	for ev: String in events:
		if ev.is_empty() or ev.unicode_at(0) > 32:
			continue
		indent_format = ev.substr(0, ev.length() - ev.strip_edges(true, false).length())
		break


## Stores all events in their text format and returns them as a string
func as_text() -> String:
	var result := ""

	if events_processed:
		var indent := 0
		for idx in range(0, len(events)):
			var event: DialogicEvent = events[idx]

			if event.event_name == 'End Branch':
				indent -= 1
				continue

			if event != null:
				for i in event.empty_lines_above:
					result += indent_format.repeat(indent)+"\n"
				result += indent_format.repeat(indent)+event.event_node_as_text.replace('\n', "\n"+indent_format.repeat(indent)) + "\n"
			if event.can_contain_events:
				indent += 1
			if indent < 0:
				indent = 0
	else:
		for event in events:
			result += str(event)+"\n"

		result.trim_suffix('\n')

	return result.strip_edges()


## Returns the index of the event that corresponds to a specific line
func get_index_from_text_line(text:String, line) -> int:
	from_text(text)
	process()
	return text_lines_indexed[line]


## Method that loads all the event resources from the strings, if it wasn't done before
func process(event_lines: Variant = null, retain_source: bool = true) -> void:
	if len(events) == 0:
		return

	if typeof(events[0]) == TYPE_STRING:
		events_processed = false

	# if the timeline is already processed
	if events_processed:
		for event in events:
			event.event_node_ready = true
		return

	events = _process_lines(event_lines, retain_source, Callable())
	events_processed = true


func _process_lines(event_lines: Variant, retain_source: bool, collect_caption: Callable) -> Array:
	var event_cache := DialogicResourceUtil.get_event_cache()
	var end_event := DialogicEndBranchEvent.new()

	var reusable: DialogicTextEvent
	var prev_indent := 0
	indent_format = ""
	var processed_events := []
	text_lines_indexed = {}

	# this is needed to add an end branch event even to empty conditions/choices
	var prev_was_opener := false

	var lines := events
	var idx := -1
	var empty_lines := 0
	while idx < lines.size()-1:
		idx += 1
		if retain_source: text_lines_indexed[idx] = processed_events.size()

		# make sure we are using the string version, in case this was already converted
		var line := ""
		if typeof(lines[idx]) == TYPE_STRING:
			line = lines[idx]
		else:
			line = lines[idx].event_node_as_text

		## Ignore empty lines, but record them in @empty_lines
		var line_stripped: String = line.strip_edges(true, false)
		if line_stripped.is_empty():
			empty_lines += 1
			continue

		if event_lines != null:
			event_lines[processed_events.size()] = idx + 1

		## Add an end event if the indent is smaller then previously
		var indent := line.length() - line_stripped.length()
		if indent > 0:
			var prefix := line.left(indent)
			if indent_format.is_empty():
				indent_format = prefix
			elif indent_format not in prefix:
				printerr("Timeline contains varying indentation. Found {0} instead of expected {1}.".format([prefix, indent_format]))
		if indent < prev_indent:
			@warning_ignore("integer_division")
			for i in range(prev_indent / indent_format.length() - indent / indent_format.length()):
				processed_events.append(end_event.duplicate())
		## Add an end event if the indent is the same but the previous was an opener
		## (so for example choice that is empty)
		if prev_was_opener and indent <= prev_indent:
			processed_events.append(end_event.duplicate())

		prev_indent = indent

		## Now we process the event into a resource
		## by checking on each event if it recognizes this string
		var event_content: String = line_stripped
		var event: DialogicEvent
		if reusable != null and event_content.begins_with("\\") and event_cache.back().get_script() == DialogicTextEvent \
				and _uses_default_resource(event_cache.back()) \
				and DialogicUtil.get_custom_event_defaults("Text").is_empty():
			event = reusable
			reusable = null
			event.text = ""
			event._translation_id = ""
			event.event_node_ready = false
		else:
			event = event_from_string(event_content, event_cache)

		event.empty_lines_above = empty_lines
		# add the following lines until the event says it's full or there is an empty line
		while not event.is_string_full_event(event_content):
			idx += 1
			if retain_source: text_lines_indexed[idx] = processed_events.size()
			if idx == lines.size():
				break

			var following_line_stripped: String = lines[idx].strip_edges(true, false)

			if following_line_stripped.is_empty():
				break

			if event_lines != null and not event_lines.has(processed_events.size()):
				event_lines[processed_events.size()] = idx + 1

			event_content += "\n"+following_line_stripped

		if retain_source or event.get_script() != DialogicTextEvent:
			event.event_node_as_text = event_content
		event._load_from_string(event_content)

		if collect_caption.is_valid() and event.get_script() == DialogicTextEvent \
				and collect_caption.call(event, processed_events.size()):
			processed_events.append(null)
			if event.portrait.is_empty() and _uses_default_resource(event) and DialogicUtil.get_custom_event_defaults("Text").is_empty():
				reusable = event
		else:
			processed_events.append(event)
		prev_was_opener = event.can_contain_events
		empty_lines = 0

	if prev_indent > 0:
		for i in range(prev_indent):
			processed_events.append(end_event.duplicate())

	if indent_format.is_empty():
		indent_format = "\t"
	return processed_events



## This method makes sure that all events in a timeline are correctly reset
func clean() -> void:
	if not events_processed:
		return
	reference()
	# This is necessary because otherwise INTERNAL GODOT ONESHOT CONNECTIONS
	# are disconnected before they can disconnect themselves.
	await Engine.get_main_loop().process_frame

	for event:DialogicEvent in events:
		for con_in in event.get_incoming_connections():
			con_in.signal.disconnect(con_in.callable)

		for sig in event.get_signal_list():
			for con_out in event.get_signal_connection_list(sig.name):
				con_out.signal.disconnect(con_out.callable)
	unreference()


static func event_from_string(event_content:String, event_cache:Array) -> DialogicEvent:
	# Text serialization uses this escape to keep command-looking prose literal.
	if event_content.begins_with("\\"):
		return _instantiate_event(event_cache.back())
	for prototype: DialogicEvent in event_cache:
		if prototype._test_event_string(event_content):
			return _instantiate_event(prototype)
	return DialogicTextEvent.new()


static func _uses_default_resource(prototype: DialogicEvent) -> bool:
	return not Engine.is_editor_hint() and not prototype.resource_local_to_scene \
			and prototype.resource_name.is_empty() and prototype.get_meta_list().is_empty()


static func _instantiate_event(prototype: DialogicEvent) -> DialogicEvent:
	if _uses_default_resource(prototype):
		var script: Script = prototype.get_script()
		if script == DialogicTextEvent or script == DialogicCommentEvent \
				or script == DialogicLabelEvent or script == DialogicReturnEvent:
			return script.new()
	return prototype.duplicate()
