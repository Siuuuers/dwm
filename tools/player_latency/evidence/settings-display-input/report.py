from pathlib import Path
import re,json,csv
from statistics import median
root=Path(__file__).resolve().parent
samples=[];counts={}
for folder in ('linux','windows','mouse','windows-mouse'):
    directory=root/folder
    if not directory.exists(): continue
    trials=sorted(directory.glob('[1-8]-*.log'))
    if not trials: continue
    assert len(trials)==8,folder
    counts[folder]=0
    for f in trials:
        trial,rev=f.stem.split('-')
        raw=f.read_text()
        assert 'All tests passed!' in raw,f
        counts[folder]+=int(re.search(r'Asserts\s+(\d+)',raw)[1])
        data=[json.loads(x) for x in re.findall(r'DISPLAY_INPUT (.+)',raw)]
        assert len(data) in (4,8) and all(v['frames']>=1 and v['draw_us']>=v['dispatch_us'] for v in data)
        assert len({(v['cycle'],v['target']) for v in data})==len(data)
        if folder.startswith('windows'):
            bounds=[json.loads(x) for x in re.findall(r'DISPLAY_BOUNDS (.+)',raw)]
            assert len(bounds)==2 and all(b['client']==b['work_area'] for b in bounds)
        for d in data:
            samples.append(dict(series=folder,trial=int(trial),revision=rev,**d))
with (root/'samples.csv').open('w') as f:
    w=csv.DictWriter(f,fieldnames=list(samples[0]));w.writeheader();w.writerows(samples)
with (root/'medians.csv').open('w') as f:
    w=csv.writer(f);w.writerow(['series','target','phase','base_ms','draft_ms','speedup'])
    for series in counts:
        for target in sorted({r['target'] for r in samples if r['series']==series}):
            for phase in ('dispatch_us','draw_us'):
                values=[]
                for rev in ('base','draft'):
                    per_run=[]
                    for trial in sorted({r['trial'] for r in samples if r['series']==series and r['revision']==rev}):
                        points=[r[phase]/1000 for r in samples if (r['series'],r['target'],r['trial'])==(series,target,trial)]
                        assert len(points)==2
                        per_run.append(median(points))
                    assert len(per_run)==4
                    values.append(median(per_run))
                w.writerow([series,target,phase,*[round(v,3) for v in values],round(values[0]/values[1],3)])
print('Assertions per series:',counts)
