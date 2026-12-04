extends SceneTree

const PANEL := preload("res://scripts/ui/minesweeper/MinesweeperPanel.gd")

func _initialize() -> void:
	var rows := FileAccess.get_file_as_string(OS.get_environment("DWM_LAYOUT_SEQUENCE")).strip_edges().split("\n")
	var panel: Control = PANEL.new()
	var times: Array = []
	var kinds: Array = []
	var last_args: Array = []
	var last_layout_key: Array = []
	for line in rows:
		var parts := line.split(" ")
		var args: Array = bytes_to_var(parts[0].hex_decode())
		var expected: Dictionary = bytes_to_var(parts[1].hex_decode())
		panel.worksheet.view_controls_external = args[11]
		panel.layout_height = args[12]
		var view := {"register": args[0], "assignments": args[1]}
		var layout_key := args.duplicate()
		layout_key[0] = args[0].duplicate()
		layout_key[0].erase("foresight")
		var kind := "layout_change"
		if last_args.is_empty():
			kind = "cold"
		elif last_args == args:
			kind = "same"
		elif last_layout_key == layout_key:
			kind = "foresight_only"
		kinds.append(kind)
		last_args = args
		last_layout_key = layout_key
		var started := Time.get_ticks_usec()
		var result: Dictionary = panel._measure(view,args[2],args[3],args[4],args[5],args[6],args[7],args[8],args[9],args[10])
		var elapsed := Time.get_ticks_usec() - started
		if result != expected:
			printerr("Layout mismatch on call ", times.size(), ": ", result, " versus ", expected)
			panel.free()
			quit(1)
			return
		times.append(elapsed)
	print("LAYOUT_KINDS ", JSON.stringify(kinds))
	print("LAYOUT_TIMES ", JSON.stringify(times))
	panel.free()
	quit()
