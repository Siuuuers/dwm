from pathlib import Path
from collections import defaultdict
from statistics import median
import csv,json
root=Path(__file__).resolve().parent
samples=defaultdict(list)
for i in range(1,4):
    lines=(root/f'first-{i}.log').read_text().splitlines()
    assert 'Verified original manual slot bytes' in lines
    rows=[json.loads(l[6:]) for l in lines if l.startswith('SPANS ')]
    assert [trial for trial,_ in rows]==[0,1,2]
    for trial,spans in rows:
        totals=defaultdict(float)
        for name,a,b in spans:totals[name]+=(b-a)/1000
        for name,value in totals.items():samples['first' if trial==0 else 'repeat',name].append(value)
with (root.parent/'theme.csv').open('w',newline='') as f:
    writer=csv.writer(f)
    writer.writerow(['opening','phase','median_ms_when_called','observations'])
    for (stage,name),values in sorted(samples.items()):
        writer.writerow([stage,name,round(median(values),3),len(values)])
