"""Summarize the fresh-process single flag workload."""
from pathlib import Path
import csv
import json
import re
from statistics import median
from zipfile import ZipFile

r=Path(__file__).resolve().parent
inputs={}
if (r/'action-win.zip').exists():
    with ZipFile(r/'action-win.zip') as z:
        member=next(p for p in z.namelist() if p.endswith('_Measure single flag input.txt'))
        log=z.read(member).decode('utf-8-sig')
    inputs['Windows editor']={m[1]:json.loads(m[2]) for m in re.finditer(r'FLAG_TRIAL (\d+-\w+) (\{[^\r\n]+\})',log)}
    (r/'single-flag-windows.json').write_text(json.dumps(inputs['Windows editor'],indent=2)+'\n')
else:
    inputs['Windows editor']=json.loads((r/'single-flag-windows.json').read_text())
if (r/'action-1-base.log').exists():
    inputs['Linux editor']={}
    for p in r.glob('action-[0-9]*-*.log'):
        txt=p.read_text(); assert 'All tests passed!' in txt and re.search(r'Asserts\s+87\b',txt)
        m=re.search(r'ONE_FLAG_RESULT (\{[^\n]+\})',txt)
        inputs['Linux editor'][p.stem.removeprefix('action-')]=json.loads(m[1])
    (r/'single-flag-linux.json').write_text(json.dumps(inputs['Linux editor'],indent=2)+'\n')
else:
    inputs['Linux editor']=json.loads((r/'single-flag-linux.json').read_text())
points={}; hashes={}; history=set(); groups={}
for host,data in inputs.items():
    assert len(data)==12
    for trial,v in data.items():
        n,rev=trial.split('-');group=(int(n)-1)//3+1
        assert v['index']==0
        history.add(v['history'])
        assert v['flag_pixels']!=v['unflag_pixels']
        for action in ('flag','unflag'):
            digest=v[action+'_pixels'];assert hashes.setdefault((host,action),digest)==digest
            assert len(v[action])==12 and all(0<x<=y for x,y in v[action])
            for i,field in enumerate(('dispatch','draw')):
                value=median(obs[i] for obs in v[action])/1000
                key=(host,rev,action,field)
                groups.setdefault(key,[]).append(value)
                assert (*key,group) not in points
                points[*key,group]=value
assert len(history)==1
with (r/'single-flag-samples.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['host','revision','action','endpoint','round','ms']);w.writerows([(*k,x) for k,x in points.items()])
with (r/'single-flag-results.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['host','revision','action','endpoint','processes','median_ms','min_ms','max_ms'])
    for k,values in groups.items():
        assert len(values)==4
        w.writerow([*k,4,median(values),min(values),max(values)])
