from pathlib import Path
p=Path('autoload/ApplicationBootstrap.gd');s=p.read_text();needle='\t\tpanel = load("res://scripts/ui/SceneChallengePanel.gd").new()'
assert s.count(needle)==1
s=s.replace(needle,'''		var resources: Array[Resource] = []
		var paths: Array[String] = []
		if OS.get_environment("SPLIT_CHALLENGE") == "1":
			for script_name: String in ["Theme", "Cell", "Grid", "ScrollRail", "WorksheetLayout", "ChromeCopy", "ActionButton", "SheetRow", "InformationSheet", "Worksheet", "Dock"]:
				paths.append("res://scripts/ui/minesweeper/Minesweeper" + script_name + ".gd")
		paths.append("res://scripts/ui/SceneChallengePanel.gd")
		for path in paths:
			var cached := ResourceLoader.has_cached(path)
			var t := Time.get_ticks_usec()
			resources.append(load(path))
			var elapsed := Time.get_ticks_usec()-t
			Engine.get_meta("computer_trace").append([path.get_file(),elapsed,cached])
		var t := Time.get_ticks_usec()
		panel = resources.back().new()
		Engine.get_meta("computer_trace").append(["Construct",Time.get_ticks_usec()-t,false])
		t = Time.get_ticks_usec()''').replace('mount.add_child(panel)\n\t\tif not panel.bind(_retained_dating','mount.add_child(panel)\n\t\tEngine.get_meta("computer_trace").append(["Mount",Time.get_ticks_usec()-t,false])\n\t\tif not panel.bind(_retained_dating')
p.write_text(s)
