from pathlib import Path
import sys
p=Path(sys.argv[1]); s=p.read_text()
a=s.index('func _refresh_presentation()');b=s.index('func _build_actions()',a)
body=s[a:b].replace('\tfor locator in LOCATORS:', '\tvar started:=Time.get_ticks_usec()\n\tfor locator in LOCATORS:').replace('\tvar record: Dictionary = _records[selected_locator]','\tvar labels_done:=Time.get_ticks_usec()\n\tvar record: Dictionary = _records[selected_locator]').replace('\tnavigation_state_changed.emit()','\tnavigation_state_changed.emit()\n\tprint("REDRAW ",JSON.stringify({"locator":selected_locator,"labels_geometry_us":labels_done-started,"detail_actions_us":Time.get_ticks_usec()-labels_done}))')
p.write_text(s[:a]+body+s[b:])
