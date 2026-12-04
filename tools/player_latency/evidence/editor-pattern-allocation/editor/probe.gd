extends SceneTree

class Suggestions extends Node:
	var character := ""
	func suggest_portraits(_edit: TextEdit, name_text: String) -> void:
		character = name_text

class Colors extends SyntaxHighlighter:
	enum Modes {TEXT_EVENT_ONLY, FULL_HIGHLIGHTING}
	var mode := Modes.FULL_HIGHLIGHTING
	var character_name_color := Color.GREEN
	var character_portrait_color := Color.AQUA
	var normal_color := Color.WHITE
	var string_color := Color.BLUE
	var variable_color := Color.RED
	func dict_get_color_at_column(_colors: Dictionary, _column: int) -> Color:
		return normal_color
	func color_region(colors: Dictionary, _color: Color, _text: String, _start: String, _end: String, _from: int) -> Dictionary:
		return colors

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var event := DialogicTextEvent.new()
	var edit := CodeEdit.new()
	root.add_child(edit)
	edit.text = '"Ms Rose" ('
	edit.set_caret_column(edit.text.length())
	var completion := Suggestions.new()
	event._get_code_completion(completion, edit, edit.text, "", "(")
	var highlighter := Colors.new()
	var line := '"Ms Rose" (smile): [b]Tea[/b] <now/later>'
	var positions := event._get_syntax_highlighting(highlighter, {}, line)
	var matches := []
	for match_result: RegExMatch in event.text_effects_regex.search_all(line):
		matches.append(match_result.get_string())
	if completion.character != "Ms Rose" or positions.size() < 6 or matches != ["[b]","[/b]"] or event.text_random_word_regex.search(line).get_string() != "<now/later>":
		quit(1)
		return
	print("AUTHORING ", JSON.stringify([completion.character,positions,matches]))
	edit.free()
	completion.free()
	quit()
