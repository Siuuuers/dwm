import re
from pathlib import Path
methods={
 'autoload/ApplicationBootstrap.gd': ['open_scene_settings','open_scene_apps','_ensure_scene_desktop'],
 'scripts/ui/ComputerDesktop.gd': ['open_app'],
 'scripts/ui/SettingsContent.gd': ['_ready','_build_content','refresh_labels','apply_text_size','_on_visibility_changed'],
 'scripts/ui/SettingsControlsSheet.gd': ['_ready','refresh'],
 'scripts/ui/SettingsPanelController.gd': ['bind','refresh'],
}
for path,names in methods.items():
    file=Path(path)
    original=file.read_text()
    for name in names:
        pattern=rf'^func {name}\(([^)]*)\) -> (\w+):'
        match=re.search(pattern,original,re.M)
        assert match,(path,name)
        args=[a.strip().split(':')[0].strip() for a in match[1].split(',') if a.strip()]
        method=f'_time_{file.stem}_{name}'
        call=f'{method}({", ".join(args)})'
        lines=[match[0],'\tvar begin_time := Time.get_ticks_usec()']
        if match[2]=='void':
            lines.append('\t'+call)
        else:
            lines.append(f'\tvar reply: {match[2]} = {call}')
        lines+=['\tvar end_time := Time.get_ticks_usec()', '\tif Engine.has_meta("settings_trace"):',f'\t\tEngine.get_meta("settings_trace").append(["{file.stem}.{name}",begin_time,end_time])']
        if match[2]!='void': lines.append('\treturn reply')
        lines+=['',match[0].replace('func '+name+'(', 'func '+method+'(')]
        original=original[:match.start()]+'\n'.join(lines)+original[match.end():]
    file.write_text(original)
