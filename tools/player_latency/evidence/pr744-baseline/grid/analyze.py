from collections import defaultdict
import csv
import json
from pathlib import Path
from statistics import median
p=Path(__file__).resolve().parent
rows=[]
def union(intervals):
    total=0; stop=-1
    for start,end in sorted(intervals):
        total+=max(0,end-max(stop,start))
        stop=max(stop,end)
    return total
for order in range(6):
    lines=(p/f'order-{order}.log').read_text().splitlines()
    assert lines.count('ROUTE_DONE')==1 and not any(s.startswith(('ERROR:', 'SCRIPT ERROR:')) for s in lines)
    actual=[json.loads(s[5:]) for s in lines if s.startswith('TIER ')]
    reference=(p.parent/'tiers/linux'/f'base-{order}-1.log').read_text().splitlines()
    assert actual==[json.loads(s[5:]) for s in reference if s.startswith('TIER ')]
    traces=[json.loads(s[6:]) for s in lines if s.startswith('SPANS ')]
    assert [t[0] for t in traces]==['tier_intermediate','tier_expert','tier_beginner']
    for tier,start,end,spans in traces:
        inclusive=defaultdict(int);exclusive=defaultdict(int);calls=defaultdict(int)
        prior=[]
        for name,a,b in spans:
            assert start<=a<=b<=end
            inclusive[name]+=b-a
            exclusive[name]+=b-a-union([(c,d) for c,d in prior if a<=c and d<=b])
            calls[name]+=1
            prior.append((a,b))
        remaining=end-start-union(prior)
        assert remaining+sum(exclusive.values())==end-start
        rows.append((order,tier,'other dispatch',1,remaining/1000,remaining/1000))
        for n in calls:
            rows.append((order,tier,n,calls[n],inclusive[n]/1000,exclusive[n]/1000))
with (p/'spans.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow('order tier function calls inclusive_ms exclusive_ms'.split());w.writerows(rows)
for tier in ['tier_intermediate','tier_expert','tier_beginner']:
    names=sorted({r[2] for r in rows if r[1]==tier})
    summary={name:median(sum(r[-1] for r in rows if r[1]==tier and r[0]==o and r[2]==name) for o in range(6)) for name in names}
    print(tier,', '.join(f'{k} {v:.2f} ms' for k,v in sorted(summary.items(),key=lambda x:-x[1])[:4]))
