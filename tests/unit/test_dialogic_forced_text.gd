extends "res://addons/gut/test.gd"

func test_editor_fields_are_writable_and_private_to_each_event() -> void:
	var first := DialogicTextEvent.new()
	var second := DialogicTextEvent.new()
	var fields := first.editor_list
	assert_false(fields.is_read_only())
	assert_true(is_same(fields, first.editor_list))
	fields.append({"name": "caption"})
	assert_eq(first.editor_list.size(), 1)
	assert_true(second.editor_list.is_empty())
	assert_false(is_same(fields, second.editor_list))
	var assigned := []
	var third := DialogicTextEvent.new()
	third.editor_list = assigned
	assert_true(is_same(assigned, third.editor_list))
	third.add_header_label("Title")
	assert_eq(assigned.size(), 1)

func test_event_folder_uses_the_owning_script_and_keeps_explicit_overrides() -> void:
	for event: DialogicEvent in [DialogicTextEvent.new(), DialogicCommentEvent.new(), CustomText.new()]:
		var expected: String = event.get_script().resource_path.get_base_dir()
		assert_eq(event.this_folder, expected)
		assert_eq(event.this_folder, expected)
		event.this_folder = "res://override"
		assert_eq(event.this_folder, "res://override")
		event.this_folder = ""
		assert_eq(event.this_folder, "")
	var overridden := DialogicTextEvent.new()
	overridden.this_folder = "res://before_first_read"
	assert_eq(overridden.this_folder, "res://before_first_read")

func test_timeline_uses_first_indented_line_and_resets_between_sources() -> void:
	var timeline := DialogicTimeline.new()
	for source: String in ["title\n\n  \ttext\n    next", "plain\nno indent", "\t\t\n space", "",
			"\u3000wide\n\tindented", "\r\nnext", " \n", "中文\n한국어\n  line"]:
		var expected := ""
		for line: String in source.split("\n"):
			expected = line.left(line.length() - line.strip_edges(true, false).length())
			if not expected.is_empty(): break
		timeline.from_text(source)
		assert_eq(timeline.indent_format, expected)
		assert_eq(timeline.events, Array(source.split("\n")))

func test_text_follows_live_character_directory_replacement() -> void:
	var original := DialogicResourceUtil.get_directory("dch")
	Engine.remove_meta("dch_directory")
	var detached := DialogicResourceUtil.get_directory(".dch")
	assert_true(is_same(detached, DialogicResourceUtil.get_directory("dch")))
	var speaker := DialogicCharacter.new()
	detached["DirectoryProbe"] = speaker
	var line := DialogicTextEvent.new()
	line.from_text("DirectoryProbe: First")
	assert_true(is_same(line.character, speaker))
	assert_false(ProjectSettings.get_setting("dialogic/directories/dch_directory", {}).has("DirectoryProbe"))
	var replacement := DialogicCharacter.new()
	DialogicResourceUtil.set_directory(".dch", {"DirectoryProbe": replacement})
	line.from_text("DirectoryProbe: Second")
	assert_true(is_same(line.character, replacement))
	DialogicResourceUtil.set_directory("dch", original)

func test_label_parsing_preserves_names_display_text_and_unmatched_input() -> void:
	var event := DialogicLabelEvent.new()
	for row in [
		["label title (Opening)", "title", "Opening"],
		["  label   reading.chapter.1  ", "reading.chapter.1", ""],
		["label  次の 場面 ( 次 )", "次の 場面", "次"],
		["label\tignored", "次の 場面", "次"],
		["label ", "次の 場面", "次"],
		["label name)", "name)", ""],
		["label next (open", "next", ""],
		["prefix label final (A) (B)", "final", "A) (B"],
	]:
		event.from_text(row[0])
		assert_eq(event.name, row[1], row[0])
		assert_eq(event.display_name, row[2], row[0])

func test_forced_text_matches_native_classification_and_parsing() -> void:
	var cache := DialogicResourceUtil.get_event_cache()
	for source: String in ["label opening", "return", "if true:", "# comment", "- choice",
			"[wait time=1]", "<<END BRANCH>>", "_: First\\: line\ncontinued #id:line.test",
			'"Parser Speaker": Hello', "One[n]Two[n+]Three"]:
		for prefix: String in ["", "\\"]:
			var content := prefix + source
			var expected: DialogicEvent
			for prototype: DialogicEvent in cache:
				if prototype._test_event_string(content):
					expected = prototype.duplicate()
					break
			var actual := DialogicTimeline.event_from_string(content, cache)
			assert_eq(actual.get_script(), expected.get_script(), content)
			assert_false(is_same(actual, cache.back()))
			if not prefix.is_empty():
				assert_true(actual is DialogicTextEvent)
				actual._load_from_string(content)
				expected._load_from_string(content)
				assert_eq(actual.to_text(), expected.to_text(), content)
				assert_eq(actual._translation_id, expected._translation_id)

func test_builtin_event_fast_path_covers_storage_properties() -> void:
	for prototype: DialogicEvent in [DialogicTextEvent.new(), DialogicCommentEvent.new(),
			DialogicLabelEvent.new(), DialogicReturnEvent.new()]:
		var stored := []
		for property: Dictionary in prototype.get_property_list():
			if property.usage & PROPERTY_USAGE_STORAGE:
				stored.append(str(property.name))
		stored.sort()
		assert_eq(stored, ["resource_local_to_scene", "resource_name", "script"])

func test_control_events_match_duplicates_and_keep_custom_storage() -> void:
	var prototypes := {
		"label first": DialogicLabelEvent.new(),
		"# note": DialogicCommentEvent.new(),
		"return": DialogicReturnEvent.new(),
	}
	for source: String in prototypes:
		var prototype: DialogicEvent = prototypes[source]
		var actual := DialogicTimeline.event_from_string(source, [prototype])
		var expected: DialogicEvent = prototype.duplicate()
		assert_same(actual.get_script(), expected.get_script())
		assert_false(is_same(actual, prototype))
		actual._load_from_string(source)
		expected._load_from_string(source)
		assert_eq(actual.to_text(), expected.to_text())
		prototype.set_meta("note", source)
		var copy := DialogicTimeline.event_from_string(source, [prototype])
		assert_eq(copy.get_meta("note"), source)

func test_forced_text_preserves_custom_prototypes() -> void:
	var prototype := DialogicTextEvent.new()
	var cache := [prototype]
	prototype.resource_name = "Narration"
	var named := DialogicTimeline.event_from_string("\\return", cache)
	assert_eq(named.resource_name, "Narration")
	prototype.resource_name = ""
	prototype.resource_local_to_scene = true
	var local := DialogicTimeline.event_from_string("\\return", cache)
	assert_true(local.resource_local_to_scene)
	prototype.resource_local_to_scene = false
	prototype.set_meta("speaker", "Narrator")
	var annotated := DialogicTimeline.event_from_string("\\return", cache)
	assert_eq(annotated.get_meta("speaker"), "Narrator")
	annotated.remove_meta("speaker")
	assert_true(prototype.has_meta("speaker"))
	var custom := CustomText.new()
	var copied := DialogicTimeline.event_from_string("\\return", [custom])
	assert_true(copied is CustomText)
	assert_false(is_same(copied, custom))

class CustomText extends DialogicTextEvent:
	pass

func test_compiler_retains_raw_text_for_custom_text_events() -> void:
	var original := DialogicResourceUtil.event_cache
	DialogicResourceUtil.event_cache = [CustomText.new()]
	var timeline := DialogicTimeline.new()
	timeline.from_text("\\Caption #id:caption")
	timeline.process({}, false)
	DialogicResourceUtil.event_cache = original
	assert_eq(timeline.events.size(), 1)
	assert_true(timeline.events[0] is CustomText)
	assert_eq(timeline.events[0].event_node_as_text, "\\Caption #id:caption")

func test_forced_text_events_keep_independent_caption_state() -> void:
	var cache := DialogicResourceUtil.get_event_cache()
	var first: DialogicTextEvent = DialogicTimeline.event_from_string("\\First", cache)
	var second: DialogicTextEvent = DialogicTimeline.event_from_string("\\Second", cache)
	assert_false(is_same(first, second))
	first._load_from_string("\\First #id:line.first")
	second._load_from_string("\\Second #id:line.second")
	first.state = DialogicTextEvent.States.DONE
	assert_eq(second.state, DialogicTextEvent.States.IDLE)
	assert_eq(first.text, "First")
	assert_eq(second.text, "Second")
	assert_eq(first._translation_id, "line.first")
	assert_eq(second._translation_id, "line.second")

func test_plain_and_speaker_dialogue_preserve_text() -> void:
	var event := DialogicTextEvent.new()
	for pair: Array in [["First line", "First line"], ["A\\\ncontinued", "A\ncontinued"],
			["<Empty Text Event>", ""], ["A\\: B", "A: B"], ["日本語", "日本語"]]:
		event.from_text(pair[0])
		assert_eq(event.text, pair[1])
		assert_null(event.character)
	event.from_text('"Test Speaker": Hello')
	assert_eq(event.character.display_name, "Test Speaker")
	assert_eq(event.text, "Hello")


class CountingDialogText extends RichTextLabel:
	static var created := 0

	func _init() -> void:
		created += 1

func test_plain_caption_retires_effects_without_copying_the_dialogue_label() -> void:
	var label := CountingDialogText.new()
	label.bbcode_enabled = true
	add_child_autofree(label)
	label.add_to_group("dialogic_dialog_text")
	assert_eq(get_tree().get_first_node_in_group("dialogic_dialog_text"), label)

	var text := get_node("/root/Dialogic").get_subsystem("Text") as Node
	assert_eq(text.parse_text_effects("[b]Hi[/b][pause=0.1]!"), "[b]Hi[/b]!")
	assert_eq(text.parsed_text_effect_info.size(), 1)
	assert_eq(text.parsed_text_effect_info[0].index, 2)

	var count := CountingDialogText.created
	assert_eq(text.parse_text_effects("Time for tea."), "Time for tea.")
	assert_true(text.parsed_text_effect_info.is_empty())
	assert_eq(CountingDialogText.created, count, "Plain dialogue needs no label copy.")
	assert_eq(text.parse_text_effects("\\[pause=1]"), "[pause=1]")
	assert_true(text.parsed_text_effect_info.is_empty())
	await get_tree().process_frame

func test_editor_regexes_remain_independent_per_text_event() -> void:
	var first := DialogicTextEvent.new()
	var second := DialogicTextEvent.new()
	for property_name: String in ["text_effects_regex", "text_random_word_regex", "completion_text_character_getter_regex"]:
		var pattern: RegEx = first.get(property_name)
		assert_not_null(pattern)
		assert_same(first.get(property_name), pattern)
		assert_eq(pattern.compile("sample"), OK)
		var other: RegEx = second.get(property_name)
		assert_ne(other, pattern)
		assert_eq(other.get_pattern(), "")
	second.load_text_effects()
	assert_not_null(second.text_effects_regex.search("[color=blue]"))

func test_plain_text_and_speaker_syntax_keep_their_native_meaning() -> void:
	for example: Array in [
		["\\“Time to go.”  ", "“Time to go.”"], ["\\“one\\\ntwo”", "“one\ntwo”"],
		["  plain text  ", "plain text"], ["\\label opening", "label opening"],
		["one\\\ntwo", "one\ntwo"], ["<Empty Text Event>", ""],
		["\\前文[n]後文", "前文[n]後文"], ["time\\: evening", "time: evening"],
	]:
		var event := DialogicTextEvent.new()
		event.from_text(example[0])
		assert_eq(event.text, example[1])
		assert_null(event.character)
		assert_eq(event.portrait, "")

	var speaker := DialogicTextEvent.new()
	speaker.from_text('"Ms Rose" (red): Hello')
	assert_eq(speaker.character_identifier, "Ms Rose")
	assert_eq(speaker.portrait, "red")
	assert_eq(speaker.text, "Hello")
	var quoted := DialogicTextEvent.new()
	quoted.from_text("“Rose” (red): Hello")
	assert_eq(quoted.character_identifier, "“Rose”")
	assert_eq(quoted.portrait, "red")
	assert_eq(quoted.text, "Hello")

func test_multiline_text_keeps_speaker_portrait_and_highlight_offsets() -> void:
	for prefix: String in ["", '"Ms Rose" (red):', "_:", "Name:", "  "]:
		for body: String in ["", "\n", "“Hello”\nNext", "中文\r\nLast\n", "a\\: b", "🌹\n".repeat(512)]:
			var line := prefix + body
			var result := DialogicTextEvent.regex.search(line)
			assert_not_null(result)
			var expected := body if prefix.ends_with(":") else body.lstrip("\n")
			assert_eq(result.get_string("text"), expected)
			assert_eq(result.get_start("text"), line.length() - expected.length())
			assert_eq(result.get_end("text"), line.length())
			if prefix.begins_with('"'):
				assert_eq(result.get_string("name"), "Ms Rose")
				assert_eq(result.get_start("name"), 1)
				assert_eq(result.get_string("portrait").strip_edges(), "(red)")

func test_shortcode_requires_a_matching_name_and_delimiter() -> void:
	var event := DialogicWaitEvent.new()
	for line: String in ["[wait]", "  [wait time=1]  ", "[wait time=", "\n[wait]trailing"]:
		assert_true(event.is_valid_event(line), line)
	for line: String in ["", "wait", "[wait", "[wait ", "[wait_input]", "[wait\t]", "text [wait]", "[WAIT]"]:
		assert_false(event.is_valid_event(line), line)
