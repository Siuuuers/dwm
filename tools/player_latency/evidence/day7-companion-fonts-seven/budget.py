from pathlib import Path
from statistics import median
from collections import defaultdict
import csv,json
names=['Input dispatch','Dispatch to scene change','Scene change to first draw','First draw to caption admission','Caption admission to drawn']
groups=defaultdict(list)
rows=[]
for source in json.loads(Path('sources.json').read_text()):
    lines=Path('archived',source['file']).read_text().splitlines()
    assert 'ROUTE_DONE' in lines and not any(l.startswith('SCRIPT ERROR') for l in lines)
    def record(label):
        return json.loads(next(l.split(' ',1)[1] for l in lines if l.startswith(label+' ')))
    marks=record('TIMELINE')
    seq=['load.click','load.dispatched','scene.changed','frame.drawn','caption.admitted','caption.drawn']
    ticks=[]
    for name in seq:
        ticks.append(next(t for label,t,_ in marks if label==name and (not ticks or t>=ticks[-1])))
    spans=[(b-a)/1000 for a,b in zip(ticks,ticks[1:])]
    total=(ticks[-1]-ticks[0])/1000
    assert abs(total-record('RESTORE')[1]/1000)<2 and abs(sum(spans)-total)<1e-8
    assert record('RESTORE')[0]=='line.Day7.untouched.impulse.004'
    mode='dual' if record('CAPTION')[2] else 'en'
    before_title=record('JOURNEY')[1]/1000
    group=(source['host'],mode)
    row=(total,spans,source['series'],before_title)
    groups[group].append(row)
    for name,span in zip(names,spans):
        rows.append([*group,source['series'],source['file'],name,total,span,100*span/total])
with open('per-run.csv','w') as f:
    w=csv.writer(f);w.writerow(['host','locale','series','source_file','interval','load_to_caption_ms','interval_ms','percent_of_load']);w.writerows(rows)
for key,runs in sorted(groups.items()):
    first=[(s[2],100*s[2]/t,s.index(max(s))==2) for t,s,_,_ in runs]
    print(*key,len(runs),'processes; median first frame ms and percent; largest interval count',
          round(median(r[0] for r in first),1),round(median(r[1] for r in first),1),sum(r[2] for r in first))
    for series in sorted({r[2] for r in runs}):
        subset=[s[2]/t*100 for t,s,k,_ in runs if k==series]
        print(' ',series,len(subset),'median first-frame share',round(median(subset),1))
assert len(rows)==62*5
