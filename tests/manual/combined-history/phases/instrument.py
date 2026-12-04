from pathlib import Path
import sys
game=Path(sys.argv[1])
layer=game/'scripts/ui/witnessed/WitnessedCaptionLayer.gd'
s=layer.read_text()
a=s.index('func _on_history_requested()');b=s.index('func _history_overlay_admitted()',a)
part=s[a:b]
def before(needle, code):
 global part
 assert part.count(needle)==1,needle
 part=part.replace(needle,code+needle)
before('\tif not _history_admitted()', '\tvar h0 := Time.get_ticks_usec()\n')
before('\tvar history: Dictionary', '\tvar h1 := Time.get_ticks_usec()\n')
before('\tif not history.get', '\tvar h2 := Time.get_ticks_usec()\n')
before('\tvar opened: Dictionary', '\tvar h3 := Time.get_ticks_usec()\n')
before('\t_history_pending = false', '\tvar h4 := Time.get_ticks_usec()\n')
part=part.rstrip()+'''
	var h5 := Time.get_ticks_usec()
	print("PHASE ", JSON.stringify({"configure_us":h1-h0,"history_us":h2-h1,"retire_us":h3-h2,"pause_us":h4-h3,"present_us":h5-h4}))

'''
layer.write_text(s[:a]+part+s[b:])
pause=game/'scripts/application/lifecycle/ProductionPauseController.gd'
s=pause.read_text()
a=s.index('func request_pause(');b=s.index('func request_continue()',a)
part=s[a:b]
before('\tvar source := capture_pause_source()', '\tvar p0 := Time.get_ticks_usec()\n')
before('\t_scene = get_tree()', '\tvar p1 := Time.get_ticks_usec()\n')
before('\tlast_result = await coordinator', '\tvar p2 := Time.get_ticks_usec()\n')
before('\t_ensure_hosts(', '\tvar p3 := Time.get_ticks_usec()\n')
before('\t_refresh_presentation()', '\tvar p4 := Time.get_ticks_usec()\n')
needle='\tif show_surface or not last_result.get("ok", false): surface.open_surface()'
before(needle,'\tvar p5 := Time.get_ticks_usec()\n\tprint("PAUSE ",JSON.stringify({"capture_us":p1-p0,"bind_us":p2-p1,"coordinator_us":p3-p2,"hosts_us":p4-p3,"refresh_us":p5-p4}))\n')
pause.write_text(s[:a]+part+s[b:])
