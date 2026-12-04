import re
from pathlib import Path
methods={
    'scripts/application/lifecycle/ProductionPauseController.gd': ['_ensure_hosts','_refresh_presentation','prepare_backup_save','capture_pause_source','_backup_admission','can_save_backup'],
    'scripts/ui/pause/PauseSurface.gd': ['_sync_custody','open_direct_host','_mount_host','configure_presentation','configure_copy'],
    'scripts/ui/BackupApp.gd': ['_ready','configure_backup','refresh_view','_refresh_presentation','focus_entry','_build_actions','_apply_typography','configure_run_presentation','_presentation_candidate'],
    'scripts/application/backup/BackupPresentationPort.gd':['get_projection'],
    'scripts/application/lifecycle/PauseBackupPresentationPort.gd':['get_projection'],
}
for path,names in methods.items():
    file=Path(path)
    original=file.read_text()
    for name in names:
        pattern=rf'^func {name}\(([^)]*)\) -> (\w+):'
        match=re.search(pattern,original,re.M)
        if not match and file.stem=='PauseBackupPresentationPort' and name=='get_projection': continue
        assert match,(path,name)
        args=[a.strip().split(':')[0].strip() for a in match[1].split(',') if a.strip()]
        method=f'_time_{file.stem}_{name}'
        call=f'{method}({", ".join(args)})'
        lines=[match[0],'\tvar begin_time := Time.get_ticks_usec()']
        if match[2]=='void':
            lines.append('\t'+call)
        else:
            lines.append(f'\tvar reply: {match[2]} = {call}')
        lines+=['\tvar end_time := Time.get_ticks_usec()', '\tif Engine.has_meta("drawer_trace"):',f'\t\tEngine.get_meta("drawer_trace").append(["{file.stem}.{name}",begin_time,end_time])']
        if match[2]!='void': lines.append('\treturn reply')
        lines+=['',match[0].replace('func '+name+'(', 'func '+method+'(')]
        original=original[:match.start()]+'\n'.join(lines)+original[match.end():]
    file.write_text(original)
