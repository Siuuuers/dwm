extends SceneTree

const HISTORY := preload("res://scripts/ui/witnessed/WitnessedHistory.gd")
const THEME := preload("res://scripts/ui/witnessed/WitnessedCaptionTheme.gd")
const STORY := preload("res://scripts/localization/StoryLocalization.gd")


class HistoryServices extends Node:
	var font_style := "pixel"
	func get_presentation_profile() -> Dictionary: return {"font_style": font_style}
	func has_key(_key: String) -> bool: return true
	func get_locale() -> String: return "en"
	func t(key: String) -> String: return "Close" if key == "button.close" else "History"
	func get_contact_generation() -> int: return 0
	func has_held_contact_through(_generation: int) -> bool: return false
	func get_held_contact_count() -> int: return 0
	func get_physical_contact_id(_event: InputEvent) -> String: return ""
	func observe_physical_contact(_event: InputEvent) -> void: pass


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var screen := HISTORY.new()
	root.add_child(screen)
	var services := HistoryServices.new()
	root.add_child(services)
	var themes := [THEME.build("en", 100, "AfterHours"), THEME.build("en", 100, "AfterHours", true)]
	var admitted := func(): return true
	if not screen.configure(themes[0], services, services, admitted):
		quit(1)
		return
	var en := STORY.catalog("en")
	var ja := STORY.catalog("ja")
	for size: int in [1, 18, 116]:
		var rows: Array[Dictionary] = []
		for id: String in en:
			if not ja.has(id): continue
			rows.append({"text": en[id], "content_locale": "en", "secondary_text": ja[id], "secondary_locale": "ja"})
			if rows.size() == size: break
		var valid := rows.size() == size
		if valid and OS.get_cmdline_user_args().has("--font"):
			valid = await _measure_font(screen, rows, themes[0], services, admitted)
		elif valid and OS.get_cmdline_user_args().has("--toggle"):
			valid = await _measure_language(screen, rows, true)
		elif valid and OS.get_cmdline_user_args().has("--language"):
			valid = await _measure_language(screen, rows)
		elif valid and OS.get_cmdline_user_args().has("--palette"):
			valid = await _measure_palette(screen, rows, themes, services, admitted)
		elif valid:
			valid = _measure(screen, rows)
		if not valid:
			push_error("History row benchmark failed")
			screen.free()
			quit(1)
			return
	screen.free()
	services.free()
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


func _measure_palette(screen: Control, rows: Array[Dictionary], themes: Array, services: Node, admitted: Callable) -> bool:
	if not screen.present(rows): return false
	for sample in 14:
		await process_frame
		screen.dismiss()
		var theme: Theme = themes[1 - sample % 2]
		var started := Time.get_ticks_usec()
		if not screen.configure(theme, services, services, admitted) or not screen.present(rows): return false
		var elapsed := Time.get_ticks_usec() - started
		if screen._rows.get_child_count() != rows.size() * 3 - 1: return false
		for child: Node in screen._rows.get_children():
			if child is RichTextLabel:
				if child.get_theme_color("default_color") != theme.get_color("text", "WitnessedCaption"): return false
			elif child.get_theme_stylebox("separator").bg_color != theme.get_color("rule", "WitnessedCaption"):
				return false
		print("PALETTE ", rows.size(), " ", sample, " ", elapsed)
	return true


func _measure_font(screen: Control, rows: Array[Dictionary], theme: Theme, services: HistoryServices, admitted: Callable) -> bool:
	const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
	if not screen.present(rows): return false
	for sample in 14:
		await process_frame
		screen.dismiss()
		services.font_style = "readable" if sample % 2 == 0 else "pixel"
		var started := Time.get_ticks_usec()
		if not screen.configure(theme, services, services, admitted) or not screen.present(rows): return false
		var elapsed := Time.get_ticks_usec() - started
		if screen._rows.get_child_count() != rows.size() * 3 - 1: return false
		for child: Node in screen._rows.get_children():
			if child is RichTextLabel:
				var expected := TYPOGRAPHY.story_font(child.language, 100, services.font_style)
				if not is_same(child.get_theme_font("normal_font"), expected): return false
		print("FONT ", rows.size(), " ", sample, " ", elapsed)
	return true


func _measure_language(screen: Control, rows: Array[Dictionary], toggle: bool = false) -> bool:
	var alternate: Array[Dictionary] = []
	for row in rows:
		if toggle:
			alternate.append({"text": row.text, "content_locale": "en"})
		else:
			alternate.append({"text": row.secondary_text, "content_locale": "ja",
				"secondary_text": row.text, "secondary_locale": "en"})
	if not screen.present(rows): return false
	for sample in 14:
		await process_frame
		screen.dismiss()
		var next: Array[Dictionary] = alternate if sample % 2 == 0 else rows
		var before := OS.get_static_memory_usage()
		var started := Time.get_ticks_usec()
		if not screen.present(next): return false
		var elapsed := Time.get_ticks_usec() - started
		var delta := OS.get_static_memory_usage() - before
		var stride := 2 if toggle and sample % 2 == 0 else 3
		if screen._rows.get_child_count() != rows.size() * stride - 1: return false
		for index in next.size():
			var primary: RichTextLabel = screen._rows.get_child(stride * index)
			if primary.language != next[index].content_locale or primary.text != STORY.display_markup(next[index].text):
				return false
			if stride == 2: continue
			var secondary: RichTextLabel = screen._rows.get_child(stride * index + 1)
			if secondary.language != next[index].secondary_locale \
					or secondary.text != STORY.display_markup(next[index].secondary_text): return false
		print("TOGGLE " if toggle else "LANGUAGE ", rows.size(), " ", sample, " us=", elapsed, " delta_bytes=", delta)
	return true
