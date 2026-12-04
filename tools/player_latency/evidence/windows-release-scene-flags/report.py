from pathlib import Path
from zipfile import ZipFile
from statistics import median
import csv,json,re
root=Path(__file__).resolve().parent
if (root/'logs.zip').exists():
    data={}
    with ZipFile(root/'logs.zip') as z:
        for n in z.namelist():
            if not n.endswith('_Measure scene board in exported Windows executables.txt'): continue
            host=re.search(r'flags (one|two)',n)[1]
            s=z.read(n).decode('utf-8-sig')
            matches=re.findall(r'SCENE_TRIAL ([\w-]+) ([A-Fa-f0-9]{64}) (\{[^\n\r]+\})',s)
            assert len(matches)==12
            data[host]={k:dict(json.loads(v),engine=exe) for k,exe,v in matches}
    (root/'trials.json').write_text(json.dumps(data,indent=1)+'\n')
data=json.loads((root/'trials.json').read_text())
assert set(data)=={'one','two'}
all_results=[v for trials in data.values() for v in trials.values()]
assert len({v['engine'] for v in all_results})==1
assert len({(v['index'],v['history']) for v in all_results})==1
with (root/'timings.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['runner','action','endpoint','version','processes','median_ms','min_ms','max_ms'])
    for host,trials in sorted(data.items()):
        assert len(trials)==12
        assert len({(v['flag_pixels'],v['unflag_pixels']) for v in trials.values()})==1
        for v in trials.values():
            assert v['template'] and v['cells']==324 and v['flag_pixels']!=v['unflag_pixels']
        for action in ['flag','unflag']:
            for i,metric in enumerate(['dispatch','first draw']):
                for rev in ['base','parent','combined']:
                    reps=[v[action] for k,v in trials.items() if k.endswith('-'+rev)]
                    assert len(reps)==4 and all(len(rep)==12 and all(0<x<=y for x,y in rep) for rep in reps)
                    times=[median(row[i] for row in rep)/1000 for rep in reps]
                    w.writerow([host,action,metric,rev,4,median(times),min(times),max(times)])
with (root/'by-position.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['runner','version','action','endpoint','sequence_positions','median_ms'])
    for host,trials in sorted(data.items()):
        for rev in ['base','parent','combined']:
            for action in ['flag','unflag']:
                series=[v[action] for k,v in trials.items() if k.endswith('-'+rev)]
                for i,metric in enumerate(['dispatch','first draw']):
                    for start in [0,4,8]:
                        process_medians=[median(r[i] for r in samples[start:start+4])/1000 for samples in series]
                        w.writerow([host,rev,action,metric,f'{start+1}-{start+4}',median(process_medians)])
