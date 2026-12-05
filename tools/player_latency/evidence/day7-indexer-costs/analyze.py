import csv
from pathlib import Path
from statistics import median
from report import records,trial

rows=[]
metrics=[]
names=None
for i in range(6):
    states=[]
    for variant in ('original','profiled'):
        p=Path('linux',f'{i}-{variant}.log')
        lang,state,pixels,route=trial(p)
        assert lang=='dual'
        states.append((state,pixels))
        costs=records(p,'INDEXER_COST')
        assert len(costs)==int(variant=='profiled')
        if costs:
            elapsed,items=costs[0]
            current=[r[0] for r in items]
            assert len(current)==len(set(current))==27
            assert all(s.startswith('res://addons/dialogic/Modules/') for s in current)
            if names is None: names=current
            assert current==names
            totals=[sum(r[n] for r in items) for n in (1,2,3)]
            assert elapsed>=sum(totals)
            metrics.append([i,elapsed,*totals,elapsed-sum(totals)])
            rows.extend((i,path,*values) for path,*values in items)
    assert states[0]==states[1]
with open('modules.csv','w') as f:
    w=csv.writer(f);w.writerow(['pair','path','exists_us','load_us','new_and_append_us']);w.writerows(rows)
with open('totals.csv','w') as f:
    w=csv.writer(f);w.writerow(['pair','discovery_us','exists_us','load_us','new_and_append_us','remaining_us']);w.writerows(metrics)
for n,k in enumerate(['Discovery','Exists checks','Script loads','Instantiation and insertion','Remaining discovery work'],1):
    print(k,round(median(r[n] for r in metrics)/1000,3),'ms')
for path in sorted(names,key=lambda path:-median(r[3] for r in rows if r[1]==path)):
    print(path.split('/')[-2],round(median(r[3] for r in rows if r[1]==path)/1000,3),'ms')
