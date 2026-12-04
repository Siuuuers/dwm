from pathlib import Path
p=Path('autoload/ApplicationBootstrap.gd')
s=p.read_text();a=s.index('func open_scene_computer(');b=s.index('\nfunc ',a+1);part=s[a:b]
needle='\t\tpanel = load("res://scripts/ui/SceneChallengePanel.gd").new()'
assert part.count(needle)==1
part=part.replace(needle,'''		var tick := Time.get_ticks_usec()
		var panel_type := load("res://scripts/ui/SceneChallengePanel.gd")
		var loaded := Time.get_ticks_usec()
		panel = panel_type.new()
		var constructed := Time.get_ticks_usec()''').replace('\t\tmount.add_child(panel)','\t\tmount.add_child(panel)\n\t\tvar mounted := Time.get_ticks_usec()').replace('\tvar held :=', '''		if Engine.has_meta("computer_trace"):
			Engine.get_meta("computer_trace").append_array([["Load panel script", loaded-tick],["Construct panel",constructed-loaded],["Mount panel",mounted-constructed],["Bind owners and signals",Time.get_ticks_usec()-mounted]])
	var held :=''')
p.write_text(s[:a]+part+s[b:])
