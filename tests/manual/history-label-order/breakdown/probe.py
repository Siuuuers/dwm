from pathlib import Path
import sys,json
p=Path(sys.argv[1])
s=p.read_text()
a=s.index('func _add_caption(');b=s.index('func set_interactive',a)
fn=s[a:b].rstrip().splitlines()
chunks=[]
for l in fn[1:]:
 if l.startswith('\t\t'):chunks[-1]+='\n'+l
 else: chunks.append(l)
labels=[c.strip().splitlines()[0] for c in chunks]
Path(__file__).with_name('stages.json').write_text(json.dumps(labels,indent=2))
lines=[fn[0]]
for i,c in enumerate(chunks):lines.extend([f'\tvar tp{i} := Time.get_ticks_usec()',c])
lines.append(f'\tvar tp{len(chunks)} := Time.get_ticks_usec()')
for i in range(len(chunks)):lines.append(f'\t_detail[{i}] += tp{i+1}-tp{i}')
s=s[:a]+'\n'.join(lines)+'\n\n'+s[b:]
s=s.replace('func _rebuild_rows(',f'var _detail := {([0]*len(chunks))}\n\nfunc _rebuild_rows(')
s=s.replace('func _add_caption(', '\tprint("DETAIL ",JSON.stringify(_detail))\n\nfunc _add_caption(')
p.write_text(s)
