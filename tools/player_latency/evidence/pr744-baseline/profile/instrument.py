from pathlib import Path
import re,sys
p=Path(__file__).resolve().parent
checkout=Path(sys.argv[1])
targets={'scripts/ui/minesweeper/MinesweeperPanel.gd':['present','_measure','_place','_apply_availability','_wire_focus','_valid'],
'scripts/ui/minesweeper/MinesweeperRegister.gd':['present'],
'scripts/ui/minesweeper/MinesweeperWorksheet.gd':['present','set_view_scope'],
'scripts/ui/minesweeper/MinesweeperGrid.gd':['present','can_present'],
'scripts/application/minesweeper/MinesweeperPanelPort.gd':['select_difficulty','pull']}
for path,names in targets.items():
    f=checkout/path
    saved=p/(f.stem+'-base.txt')
    if sys.argv[2]=='restore':
        f.write_bytes(saved.read_bytes())
        continue
    source=f.read_text()
    saved.write_bytes(f.read_bytes())
    for name in names:
        match=re.search(r'^func '+name+r'\(([^)]*)\) -> (\w+):$',source,re.M)
        assert match,(path,name)
        args,kind=match.groups()
        names_only=', '.join(arg.strip().split(':',1)[0] for arg in args.split(',') if arg.strip())
        call=f'_trace_impl_{name}({names_only})'
        prefix='return ' if kind!='void' else ''
        wrapper=match[0]+'\n\tif not Engine.has_meta("tier_trace"):\n\t\t'+prefix+call+'\n'
        if kind=='void':wrapper+='\t\treturn\n'
        wrapper+='\tvar ticks := Time.get_ticks_usec()\n\t'+(f'var result: {kind} = ' if prefix else '')+call+'\n'
        wrapper+=f'\tEngine.get_meta("tier_trace").append(["{f.stem}.{name}", ticks, Time.get_ticks_usec()])\n'
        if prefix:wrapper+='\treturn result\n'
        wrapper+='\n'+match[0].replace('func '+name,'func _trace_impl_'+name)
        source=source[:match.start()]+wrapper+source[match.end():]
    f.write_text(source)
