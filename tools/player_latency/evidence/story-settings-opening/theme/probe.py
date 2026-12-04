from pathlib import Path
p=Path('scripts/ui/SettingsContent.gd');s=p.read_text();a=s.index('func apply_text_size(');b=s.index('\nfunc ',a+1);part=s[a:b]
marks=[('\t_refresh_discovered_dark_mode()',None),('\tif theme_changed:', 'Read display preferences'),('\t\tif candidate == null:', 'Build Settings theme'),('\tfor control: Control in controls.values() + test_buttons.values() + _reset_buttons.values():','Install theme and category styles'),('\tfor button: Button in _rails.values():','Update control captions'),('\tqueue_redraw()','Measure category captions'),('\tif _controls_sheet != null:\n\t\t_controls_sheet.set_presentation','Build dialog theme'),('\tfor dialog: ConfirmationDialog in confirmations.values():','Apply Controls presentation'),('\tvar sample_copy: Array','Apply reset dialog presentation')]
for needle,label in marks:
    prefix=needle[:len(needle)-len(needle.lstrip('\t'))]
    if label is None: replacement=prefix+'var stamp := Time.get_ticks_usec()\n'+needle
    else:
        replacement=prefix+'if Engine.has_meta("settings_trace"):\n'+prefix+'\tEngine.get_meta("settings_trace").append(["'+label+'",stamp,Time.get_ticks_usec()])\n'+prefix+'stamp = Time.get_ticks_usec()\n'+needle
    assert part.count(needle)>=1,needle
    part=part.replace(needle,replacement,1)
p.write_text(s[:a]+part+s[b:])
s=p.read_text()
a=s.index('func apply_text_size(')
b=s.index('\nfunc ',a+1)
part=s[a:b].rstrip()
needle='\t\tif _controls_sheet != null: _controls_sheet.refresh()\n\t\treturn'
assert part.count(needle)==1
part=part.replace(needle,needle.replace('\n\t\treturn','\n\t\tif Engine.has_meta("settings_trace"):\n\t\t\tEngine.get_meta("settings_trace").append(["Refresh unchanged Controls sheet",stamp,Time.get_ticks_usec()])\n\t\treturn'))
part+='\n\tif Engine.has_meta("settings_trace"):\n\t\tEngine.get_meta("settings_trace").append(["Size labels and controls",stamp,Time.get_ticks_usec()])\n\n'
p.write_text(s[:a]+part+s[b:])
