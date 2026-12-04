extends SceneTree

class Completion extends Node:
	var speakers: Array[String] = []
	func suggest_portraits(_text: TextEdit, speaker: String) -> void:
		speakers.append(speaker)

class Palette extends SyntaxHighlighter:
	enum Modes {TEXT_EVENT_ONLY, FULL_HIGHLIGHTING}
	var mode := Modes.FULL_HIGHLIGHTING
	var character_name_color := Color.RED
	var character_portrait_color := Color.YELLOW
	var variable_color := Color.GREEN
	var string_color := Color.BLUE
	var normal_color := Color.WHITE
	func dict_get_color_at_column(_dict: Dictionary, _column: int) -> Color:
		return normal_color
	func color_region(dict: Dictionary, _tint: Color, _line: String, _open: String, _close: String, _from: int) -> Dictionary:
		return dict

func _initialize():
	run.call_deferred()

func run():
	var boot = root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready: await process_frame
	var edit := CodeEdit.new()
	var helper := Completion.new()
	root.add_child(edit)
	root.add_child(helper)
	var sample := DialogicTextEvent.new()
	var other := DialogicTextEvent.new()
	var palette := Palette.new()
	var source := 'Priscilla (red): <Tea/Coffee> [b]Hello[/b]'
	var projection := sample._get_syntax_highlighting(palette, {0:{"color":Color.WHITE}}, source)
	if projection.size() < 7: quit(1);return
	for name in ['"Two Names" (','Priscilla (']:
		edit.text = name
		edit.set_caret_column(name.length())
		sample._get_code_completion(helper, edit, name, '', '(')
	if helper.speakers != ["Two Names","Priscilla"]: quit(2);return
	for field in ["text_effects_regex","text_random_word_regex","completion_text_character_getter_regex"]:
		var regex: RegEx = sample.get(field)
		var another: RegEx = other.get(field)
		if not is_same(regex,sample.get(field)) or is_same(regex,another) or not regex.is_valid() or another.is_valid(): quit(3);return
		var custom := RegEx.create_from_string("custom")
		other.set(field,custom)
		if not is_same(other.get(field),custom): quit(4);return
	print("EDITOR ", JSON.stringify([helper.speakers,projection]).sha256_text()," ",projection.size())
	edit.free()
	helper.free()
	await boot.request_quit()
