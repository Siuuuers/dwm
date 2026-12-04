from pathlib import Path
import re
owners={
'ui/SceneChallengePanel': ['refresh','_apply_availability','_send_action'],
'ui/minesweeper/MinesweeperWorksheet':['present','_apply_geometry','reveal_focus'],
'ui/minesweeper/MinesweeperGrid':['can_present','present','_rebuild','_reflow','_refresh_contacts','_refresh_accessibility','_repair_focus'],
'application/run/DatingPhysicalOwner':['dispatch_scene_panel_action','pull_scene_panel','_board_action','_valid_record','_scene_checkpoint','_read_scene','_include_public_board','_cell_actions','_store_scene_record']
}
for filename, funcs in owners.items():
    p=Path('scripts')/(filename+'.gd')
    text=p.read_text(encoding='utf-8')
    for fn in funcs:
        match=re.search(r'^func '+fn+r'\(([^)]*)\) -> (\w+):',text,re.M)
        if not match:continue
        header=match.group();params=[s.strip().split(':')[0] for s in match[1].split(',') if s.strip()]
        key=Path(filename).name+'.'+fn
        call='_bench_original'+fn+'('+', '.join(params)+')'
        lines=[header,'\tvar bench_enabled := Engine.has_meta(&"flag_profile")',f'\tif bench_enabled: Engine.get_meta(&"flag_profile").append(["{key}",1,Time.get_ticks_usec()])','\t'+('var bench_value = ' if match[2]!='void' else '')+call,f'\tif bench_enabled: Engine.get_meta(&"flag_profile").append(["{key}",0,Time.get_ticks_usec()])']
        if match[2]!='void':lines.append('\treturn bench_value')
        text=text.replace(header,'\n'.join(lines)+'\n\n'+header.replace('func '+fn,'func _bench_original'+fn),1)
    p.write_text(text,encoding='utf-8')
