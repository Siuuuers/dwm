import csv
import re
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
groups = [('linux', root/'final', {'base': 'parent', 'draft': 'draft'}),
          ('windows', root/'windows', {'base': 'baseline', 'parent': 'parent', 'draft': 'draft'})]
samples = []
counts = {}
for platform, directory, names in groups:
    files = list(directory.glob('[0-9]*-*.log'))
    assert len(files) == 4*len(names)
    counts[platform] = 0
    for f in files:
        run, key = f.stem.split('-')
        rev = names[key]
        data = f.read_text()
        assert 'All tests passed!' in data
        counts[platform] += int(re.search(r'Asserts\s+(\d+)', data)[1])
        phases = re.findall(r'PANEL_TIME (\w+) (\d+) (\d+)',data)
        assert [a for a,*_ in phases] == ['first_open','first_read','reply']
        for action, dispatch, frame in phases:
            for phase, value in [('dispatch',dispatch),('frame',frame)]:
                samples.append((platform, int(run), rev, action, phase, int(value)/1000))
        draw, adopt, frames = map(int,re.search(r'REPLY_PHASE (\d+) (\d+) (\d+)',data).groups())
        assert 0 < draw <= adopt and frames > 0
        for phase, value in [('pending_draw',draw),('adopt',adopt)]:
            samples.append((platform,int(run),rev,'reply',phase,value/1000))
        batches = re.findall(r'VALIDATE_BATCH (\w+) (\d+)',data)
        if platform == 'linux': assert len(batches)==3
        for kind, duration in batches:
            samples.append((platform,int(run),rev,'validate',kind,int(duration)/3000))
with (root/'samples.csv').open('w') as f:
    w=csv.writer(f)
    w.writerow(['platform','trial','revision','action','phase','milliseconds'])
    w.writerows(sorted(samples))
with (root/'medians.csv').open('w') as f:
    w=csv.writer(f); w.writerow(['platform','action','phase','baseline_ms','parent_ms','draft_ms','parent_over_draft','baseline_over_draft'])
    for platform,action,phase in dict.fromkeys((row[0],row[3],row[4]) for row in samples):
        vals = {}
        for rev in ('baseline','parent','draft'):
            v=[r[5] for r in samples if (r[0],r[2],r[3],r[4])==(platform,rev,action,phase)]
            if v:
                assert len(v)==4
                vals[rev]=median(v)
        def fmt(x): return round(x,3)
        w.writerow([platform,action,phase,fmt(vals['baseline']) if 'baseline' in vals else '',fmt(vals['parent']),fmt(vals['draft']),fmt(vals['parent']/vals['draft']),fmt(vals['baseline']/vals['draft']) if 'baseline' in vals else ''])
print(counts)
