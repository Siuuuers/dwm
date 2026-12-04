from pathlib import Path
from statistics import median
from zipfile import ZipFile
import csv, json, re
root = Path(__file__).resolve().parent
hosts = {}
linux = {}
for f in root.glob('[0-9]*.log'):
    assert 'All tests passed!' in f.read_text()
    linux[f.stem] = json.loads(re.search(r'ONE_FLAG_RESULT (\{[^\n]+\})', f.read_text())[1])
if linux:
    (root/'linux.json').write_text(json.dumps(linux, indent=1)+'\n')
if (root/'windows.zip').exists():
    with ZipFile(root/'windows.zip') as z:
        s = z.read(next(n for n in z.namelist() if n.endswith('_Measure single flag input.txt'))).decode('utf-8-sig')
    windows = {k.replace('candidate','prototype'):json.loads(v) for k,v in re.findall(r'FLAG_TRIAL (\S+) (\{[^\n\r]+\})',s)}
    (root/'windows.json').write_text(json.dumps(windows,indent=1)+'\n')
all_history = set()
with (root/'timings.csv').open('w',newline='') as handle:
    writer = csv.writer(handle)
    writer.writerow(['host','version','action','endpoint','processes','median_ms','min_ms','max_ms'])
    for host in ['linux','windows']:
        trials = json.loads((root/(host+'.json')).read_text())
        assert len(trials)==12
        assert len({(v['index'],v['history'],v['flag_pixels'],v['unflag_pixels']) for v in trials.values()}) == 1
        all_history.update(v['history'] for v in trials.values())
        for version in ['base','parent','prototype']:
            for action in ['flag','unflag']:
                selected = [v[action] for k,v in trials.items() if k.endswith('-'+version)]
                assert len(selected)==4 and all(len(t)==12 and all(0<x<=y for x,y in t) for t in selected)
                for i,endpoint in enumerate(['dispatch','draw']):
                    times = [median(row[i] for row in t)/1000 for t in selected]
                    writer.writerow([host,version,action,endpoint,4,median(times),min(times),max(times)])
assert len(all_history)==1
with (root/'grid-sizes.csv').open('w',newline='') as f:
    writer=csv.writer(f)
    writer.writerow(['version','side','cells','processes','median_ms','min_ms','max_ms'])
    for version in ['base','parent','combined']:
        runs=[dict((int(n),int(us)/100000) for n,us in re.findall(r'GRID_COST (\d+) (\d+)',p.read_text())) for p in root.glob('grid-*-'+version+'.log')]
        assert len(runs)==4 and all(set(run)=={8,12,18} for run in runs)
        for n in [8,12,18]:
            times=[run[n] for run in runs]
            writer.writerow([version,n,n*n,4,median(times),min(times),max(times)])
