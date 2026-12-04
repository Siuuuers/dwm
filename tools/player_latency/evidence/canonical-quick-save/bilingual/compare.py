import csv
import json
from pathlib import Path
from statistics import median
from collections import defaultdict

def rows(lines, prefix):
    return [json.loads(line[len(prefix):]) for line in lines if line.startswith(prefix)]

samples = defaultdict(list)
semantics = {}
with open('timings.csv', 'w') as out:
    writer = csv.writer(out)
    writer.writerow(['revision','launch','action','drawer_draw_us','save_dispatch_us','save_draw_us'])
    for launch in (1,2,3):
        for version in ('baseline','trial'):
            lines = Path(f'{version}-{launch}.log').read_text().splitlines()
            assert 'Verified original manual slot bytes' in lines
            drawer, save, resume = [rows(lines,p) for p in ('DRAWER ', 'SAVE ', 'RESTORED ')]
            assert len(drawer) == len(save) == len(resume) == 4
            for i,(d,s,r) in enumerate(zip(drawer,save,resume)):
                observed = (d['slots'], s['line'], s['status'], s['accessible'],s['selected'], s['focus'], r['focus'], r['a11y'])
                assert semantics.setdefault(i,observed) == observed
                assert s["status"] == "保存しました" and s["accessible"] == s["status"]
                timings = [d['draw'], s['dispatch'], s['draw']]
                samples[version].append(timings)
                writer.writerow([version, launch, i, *timings])
for k,v in samples.items():
    print(k,'median of launch medians ms', [round(median(median(x[j] for x in v[i:i+4]) for i in (0,4,8))/1000,2) for j in range(3)])
    print(k,'per-launch save-to-draw median ms',[round(median(x[2] for x in v[i:i+4])/1000,2) for i in (0,4,8)])
print('Saved label:',semantics[0][2])
