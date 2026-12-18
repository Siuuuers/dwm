extends SceneTree

const HISTORY := preload("res://scripts/ui/witnessed/WitnessedHistory.gd")
const THEME := preload("res://scripts/ui/witnessed/WitnessedCaptionTheme.gd")
const STORY := preload("res://scripts/localization/StoryLocalization.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var screen := HISTORY.new()
	root.add_child(screen)
	screen._admission = func(): return true
	screen.theme = THEME.build("en", 100, "AfterHours")
	for role: StringName in [&"field", &"deep", &"current", &"text", &"rule", &"focus_outer", &"focus_inner"]:
		screen._roles[role] = screen.theme.get_color(role, &"WitnessedCaption")
	screen._heading.text = "History"
	screen.close_button.text = "Close"
	var en := STORY.catalog("en")
	var ja := STORY.catalog("ja")
	for size: int in [1, 18, 116]:
		var rows: Array[Dictionary] = []
		for id: String in en:
			if not ja.has(id): continue
			rows.append({"text": en[id], "content_locale": "en", "secondary_text": ja[id], "secondary_locale": "ja"})
			if rows.size() == size: break
		if rows.size() != size or not _measure(screen, rows):
			push_error("History row benchmark failed")
			screen.free()
			quit(1)
			return
	screen.free()
	await root.get_node("ApplicationBootstrap").request_quit()


func _measure(screen: Control, rows: Array[Dictionary]) -> bool:
	var size := rows.size()
	if not screen.present(rows) or screen._rows.get_child_count() != size * 3 - 1: return false
	var info := []
	for child: Node in screen._rows.get_children():
		if child is RichTextLabel: info.append([child.name, child.language, child.get_parsed_text()])
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(var_to_bytes([info, screen.get_captions()]))
	print("ROWS ", size, " ", hash.finish().hex_encode())
	for reopen: bool in [false, true]:
		var iterations: int = ([120, 16, 3] if reopen else [1000, 200, 32])[[1, 18, 116].find(size)]
		for sample in 11:
			var started := Time.get_ticks_usec()
			for i in iterations:
				if reopen: screen.dismiss()
				if not screen.present(rows): return false
			print("ROW_TIME ", size, " ", int(reopen), " ", sample, " ", iterations, " ", Time.get_ticks_usec() - started)
	return true
