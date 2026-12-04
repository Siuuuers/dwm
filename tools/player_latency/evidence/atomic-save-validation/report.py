from pathlib import Path
from statistics import median
from zipfile import ZipFile
import csv,json,re
p=Path(__file__).resolve().parent
def linux(folder):
    rs={}
    for f in folder.glob('[0-9]*.log'):
        s=f.read_text();assert 'All tests passed!' in s
        rs[f.stem]=json.loads(re.search(r'SAVE_COST (\{[^\n]+\})',s)[1])
    return rs
def windows(src):
    with ZipFile(src) as z:
        n=next(n for n in z.namelist() if n.endswith('_Measure atomic save validation.txt'))
        return {k:json.loads(v) for k,v in re.findall(r'FLAG_TRIAL (\S+) (\{[^\r\n]+\})',z.read(n).decode('utf-8-sig'))}
if (p/'windows.zip').exists():
    data={'Linux reuse':linux(p/'final-linux'),'Linux minimal result':linux(p/'ack-linux'),'Windows reuse':windows(p/'windows.zip'),'Windows minimal result':windows(p/'ack-windows.zip')}
    (p/'trials.json').write_text(json.dumps(data,indent=1)+'\n')
else: data=json.loads((p/'trials.json').read_text())
assert len(data)==4
assert len({(v['cell'],tuple(v['states']),v['bytes']) for runs in data.values() for v in runs.values()})==1
with (p/'timings.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['series','variant','operation','processes','median_ms','min_ms','max_ms'])
    for host,runs in data.items():
        assert len(runs)==12
        for ver in ['base','parent','candidate']:
            trials=[v for k,v in runs.items() if k.endswith('-'+ver)]
            assert len(trials)==4
            for op in ['first autosave','slot_1','quicksave','autosave']:
                for i in range(1 if op=='first autosave' else 3):
                    vals=[(v['save'][1] if op=='first autosave' else v['more'][op][i])/1000 for v in trials]
                    assert min(vals)>0
                    label=op if op=='first autosave' else f'{op} write {i+1}'
                    w.writerow([host,ver,label,4,median(vals),min(vals),max(vals)])
for v,accepted in [('control',False),('memo',True),('ack',False)]:
    s=(p/f'fault-{v}.log').read_text(); x=json.loads(re.search(r'HOOK_RESULT (\[[^\n]+\])',s)[1])
    assert x[0]==accepted and 'All tests passed!' in s
logs=sorted((p/'trace-linux').glob('[0-9]*.log'))
if logs:
    traces=[]
    for f in logs:
        raw=f.read_text()
        assert 'All tests passed!' in raw
        traces.append(json.loads(re.search(r'SAVE_COST (\{[^\n]+\})',raw)[1])['spans'])
    (p/'trace.json').write_text(json.dumps(traces,indent=1)+'\n')
else: traces=json.loads((p/'trace.json').read_text())
assert len(traces)==4 and all(len(t)==2 and t[0][0]==t[1][0] and all(v[2] for v in t) for t in traces)
with (p/'checks.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['pass','median_ms','min_ms','max_ms'])
    for i,stage in enumerate(['outgoing','after promotion']):
        vals=[t[i][1]/1000 for t in traces]
        w.writerow([stage,median(vals),min(vals),max(vals)])
