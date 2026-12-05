from pathlib import Path
import json,statistics
p=Path(__file__).resolve().parent; runs=[]
for f in sorted(p.glob('trace-*.log')):
 lines=f.read_text().splitlines(); assert lines[-1]=='Verified original manual slot bytes' and 'ROUTE_DONE' in lines
 assert any(l.startswith('RESTORE ["line.Day7.untouched.impulse.004"') for l in lines)
 row,=[json.loads(l[9:]) for l in lines if l.startswith('TIMELINE ')]
 runs.append({k:t for k,t,_ in row})
assert len(runs)==6
labels=['mount.begin','caption.ready','caption.controls','caption.self_talk','caption.speech','caption.bind','caption.preferences','caption.run','caption.overlay','caption.input','caption.ready.end','mount.end']
for a,b in zip(labels,labels[1:]):
 values=[(r[b]-r[a])/1000 for r in runs];assert min(values)>=0
 print('Linux',a,b,'median ms',round(statistics.median(values),3))
