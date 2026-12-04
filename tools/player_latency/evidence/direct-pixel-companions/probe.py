from pathlib import Path
def wrap(path,needle,label):
    p=Path(path);s=p.read_text(); assert s.count(needle)==1;indent=needle[:len(needle)-len(needle.lstrip())]
    replacement=indent+'var started := Time.get_ticks_usec()\n'+needle+'\n'+indent+'if Engine.has_meta("settings_trace"):\n'+indent+'\tEngine.get_meta("settings_trace").append(['+label+', started, Time.get_ticks_usec()])'
    p.write_text(s.replace(needle,replacement))
ui=next(p for p in Path('scripts').rglob('*.gd') if 'static func multilingual_font' in p.read_text())
wrap(ui,'\t\tvar face := load(path) as FontFile','path')
wrap('scripts/ui/SettingsTheme.gd','\tresult.default_font = TYPOGRAPHY.multilingual_font(locale, percent, font_style)','"multilingual_font %s %s %s" % [locale, percent, font_style]')
