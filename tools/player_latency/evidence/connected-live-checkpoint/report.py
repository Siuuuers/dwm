import csv,json,re
from pathlib import Path
from statistics import median
from zipfile import ZipFile
p=Path(__file__).resolve().parent
data={}
if (p/'windows.zip').exists():
    with ZipFile(p/'windows.zip') as z:
        member=next(n for n in z.namelist() if n.endswith('_Measure connected checkpoints.txt'))
        data['Windows']={k:json.loads(v) for k,v in re.findall(r'FLAG_TRIAL (\S+) (\{[^\r\n]+\})',z.read(member).decode('utf-8-sig'))}
    data['Linux']={}
    for f in p.glob('[0-9]*.log'):
        raw=f.read_text()
        assert 'All tests passed!' in raw
        data['Linux'][f.stem]=json.loads(re.search(r'LIVE_COST (\{[^\n]+\})',raw)[1])
    (p/'trials.json').write_text(json.dumps(data,indent=1)+'\n')
else:
    data=json.loads((p/'trials.json').read_text())
assert set(data)=={'Linux','Windows'}
rows=[]
for host,trials in sorted(data.items()):
    assert len(trials)==12
    for version in ['base','parent','candidate']:
        reps=[v for k,v in trials.items() if k.endswith('-'+version)]
        assert len(reps)==4
        for a in ['flag','unflag']:
            assert all(len(v[a])==6 and all(0<cp<total for total,cp in v[a]) for v in reps)
            for i,metric in enumerate(['whole command','live checkpoint']):
                medians=[median(row[i] for row in v[a])/1000 for v in reps]
                rows.append([host,version,a,metric,median(medians),min(medians),max(medians)])
        for i,metric in enumerate(['record stable checkpoint','autosave latest']):
            values=[v['save'][i]/1000 for v in reps]
            assert all(x>0 for x in values)
            rows.append([host,version,'explicit save',metric,median(values),min(values),max(values)])
assert len({(v['cell'],tuple(v['states'])) for trials in data.values() for v in trials.values()})==1
assert all(len(v['states'])==14 and v['bytes']>0 for trials in data.values() for v in trials.values())
with (p/'timings.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['host','version','operation','endpoint','median_ms','min_ms','max_ms']);w.writerows(rows)
stage_files=sorted(p.glob('stage*-candidate.log'))
if stage_files:
    stage=[]
    for f in stage_files:
        raw=f.read_text();assert 'All tests passed!' in raw
        v=json.loads(re.search(r'LIVE_COST (\{[^\n]+\})',raw)[1])
        assert tuple(v['states'])==tuple(next(iter(data['Linux'].values()))['states'])
        stage.append(v['stages'])
    (p/'stages.json').write_text(json.dumps(stage,indent=1)+'\n')
else:
    stage=json.loads((p/'stages.json').read_text())
assert len(stage)==4
with (p/'stages.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['action','checkpoint_stage','median_ms','min_ms','max_ms'])
    for action in ['flag','unflag']:
        for key in sorted(stage[0][0][1]):
            times=[median(s[key] for a,s in rep if a==action)/1000 for rep in stage]
            w.writerow([action,key,median(times),min(times),max(times)])
