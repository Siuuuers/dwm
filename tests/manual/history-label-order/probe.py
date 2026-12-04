from pathlib import Path
import sys
p=Path(sys.argv[1])
s=p.read_text()
a=s.index('func _add_caption('); b=s.index('func set_interactive',a)
part=s[a:b]
for i,anchor in enumerate(['var label :=','label.add_theme_stylebox_override','var font :=','for role:','label.text =','_rows.add_child(label)']):
    part=part.replace('\t'+anchor,'\tvar t%d := Time.get_ticks_usec()\n'%i+'\t'+anchor)
part=part.rstrip()+'''
	var t6 := Time.get_ticks_usec()
	for k in 6: _costs[k] += [t1-t0,t2-t1,t3-t2,t4-t3,t5-t4,t6-t5][k]

'''
s=s[:a]+part+s[b:]
s=s.replace('func _rebuild_rows(', 'var _costs := [0,0,0,0,0,0]\n\nfunc _rebuild_rows(')
s=s.replace('func _add_caption(', '\tprint("COST ",JSON.stringify(_costs))\n\nfunc _add_caption(')
p.write_text(s)
