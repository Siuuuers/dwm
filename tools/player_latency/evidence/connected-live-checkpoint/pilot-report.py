from pathlib import Path
import json,csv,re
from statistics import median
p=Path(__file__).resolve().parent
files=sorted(p.glob('pilot*-*.log'))
if files:
    trials={}
    for f in files:
        s=f.read_text()
        assert 'All tests passed!' in s
        trials[f.stem]=json.loads(re.search(r'LIVE_COST (\{[^\n]+\})',s)[1])
    (p/'pilot.json').write_text(json.dumps(trials,indent=1)+'\n')
else: trials=json.loads((p/'pilot.json').read_text())
assert len(trials)==8 and len({tuple(v['states']) for v in trials.values()})==1
with (p/'pilot.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['version','action','metric','median_ms','min_ms','max_ms'])
    for version in ('control','proto'):
        reps=[v for k,v in trials.items() if k.endswith(version)];assert len(reps)==4
        for a in ('flag','unflag'):
            assert all(len(v[a])==6 for v in reps)
            for i,metric in enumerate(['whole command','live checkpoint']):
                vals=[median(row[i] for row in v[a])/1000 for v in reps]
                w.writerow([version,a,metric,median(vals),min(vals),max(vals)])
