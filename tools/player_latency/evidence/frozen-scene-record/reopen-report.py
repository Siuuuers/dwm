from pathlib import Path
from statistics import median
from zipfile import ZipFile
import csv,json,re
r=Path(__file__).resolve().parent
def load(host):
    saved=r/('reopen-'+host+'.json')
    if host=='Windows' and (r/'reopen-windows.zip').exists():
        with ZipFile(r/'reopen-windows.zip') as z:
            member=next(n for n in z.namelist() if n.endswith('_Measure single flag input.txt'))
            s=z.read(member).decode('utf-8-sig')
        data={k:json.loads(v) for k,v in re.findall(r'FLAG_TRIAL (\S+) (\{[^\n\r]+\})',s)}
    elif host=='Linux' and (r/'reopen').exists():
        data={}
        for p in (r/'reopen').glob('run-*.log'):
            s=p.read_text();assert 'All tests passed!' in s
            data[p.stem.removeprefix('run-')]=json.loads(re.search(r'REOPEN_COST (\{[^\n]+\})',s)[1])
    else: return json.loads(saved.read_text())
    saved.write_text(json.dumps(data,indent=1)+'\n')
    return data
states=set();imgs={};parts={}
for host in ('Windows','Linux'):
    data=load(host); assert len(data)==12
    for trial,v in data.items():
        rev=trial.split('-')[1]
        states.add(v['state']);assert imgs.setdefault(host,v['pixels'])==v['pixels']
        assert len(v['times'])==12 and all(0<x<=y for x,y in v['times'])
        for i,k in enumerate(('dispatch','draw')):
            parts.setdefault((host,rev,k),[]).append(median(t[i] for t in v['times'])/1000)
assert len(states)==1
with (r/'reopening.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['host','revision','endpoint','processes','median_ms','min_ms','max_ms'])
    for k,vals in parts.items():
        assert len(vals)==4
        w.writerow([*k,4,median(vals),min(vals),max(vals)])
