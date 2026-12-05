from pathlib import Path
import sys
p=Path(__file__).resolve().parent
f=Path(sys.argv[1])/'scripts/ui/minesweeper/MinesweeperGrid.gd'
saved=p/'grid-base.txt'
if sys.argv[2]=='restore':
    f.write_bytes(saved.read_bytes())
else:
    saved.write_bytes(f.read_bytes())
    s=f.read_text()
    start=s.index('func _rebuild() -> void:')
    stop=s.index('func _reflow()',start)
    body=s[start:stop]
    head='\tvar measuring := Engine.has_meta("tier_trace")\n\tvar mark := Time.get_ticks_usec()\n\tvar ticks := mark\n'
    body=body.replace('\twhile cell_nodes.size() >',head+'\twhile cell_nodes.size() >')
    for label,anchor in [('remove surplus cells','\twhile cell_nodes.size() <'),('create and configure new cells','\tfor index in projection.cells.size():'),('present every cell','\t_reflow()'),('position cells','\tfocused_index = _repair_focus')]:
        assert body.count(anchor)==1
        mark='\tif measuring:\n\t\tticks = Time.get_ticks_usec()\n\t\tEngine.get_meta("tier_trace").append(["'+label+'",mark,ticks])\n\t\tmark = ticks\n'
        body=body.replace(anchor,mark+anchor)
    body=body.rstrip()+'\n\tif measuring: Engine.get_meta("tier_trace").append(["restore focus and contacts", mark,Time.get_ticks_usec()])\n\n'
    f.write_text(s[:start]+body+s[stop:])
