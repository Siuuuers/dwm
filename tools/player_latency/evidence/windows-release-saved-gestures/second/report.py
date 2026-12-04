from pathlib import Path
import csv,json,re
from statistics import median
from zipfile import ZipFile
root=Path(__file__).resolve().parent
if (root/'logs.zip').is_file():
    with ZipFile(root/'logs.zip') as archive:
        src=next(n for n in archive.namelist() if n.endswith('_Measure saved game in exported Windows executables.txt'))
        rows=re.findall(r'GESTURE_TRIAL ([\w-]+) ([a-fA-F0-9]{64}) (\{[^\r\n]+\})',archive.read(src).decode('utf-8-sig'))
        imports=next(n for n in archive.namelist() if n.endswith('_Import both game revisions.txt'))
        packs=dict(re.findall(r'Z PACK_HASH (base|parent|combined) ([A-Fa-f0-9]{64})',archive.read(imports).decode('utf-8-sig')))
        assert len(packs)==3 and len(set(packs.values()))==3
        (root/'packs.json').write_text(json.dumps(packs,indent=1)+'\n')
        assert len(rows)==12
        assert len({exe for _,exe,_ in rows})==1
        (root/'trials.json').write_text(json.dumps({k:dict(json.loads(v),engine=exe) for k,exe,v in rows},indent=1)+'\n')
data=json.loads((root/'trials.json').read_text())
assert len(data)==12
assert len({v['engine'] for v in data.values()})==1
assert len({v['save'] for v in data.values()})==1
assert len({json.dumps(v['routes']) for v in data.values()})==1
assert len({v['cells'] for v in data.values()})==1
assert len({json.dumps([g[:2]+g[4:] for g in v['gestures']]) for v in data.values()})==1
for v in data.values():
    assert v['template'] and not v['editor'] and 0<v['cancel']<500000
    assert len(v['gestures'])==8
    for kind,action,dispatch,draw,start,end,sha in v['gestures']:
        assert 0<dispatch<=draw and end==start+1 and len(sha)==64
        assert kind!='touch' or dispatch>=500000
with (root/'timings.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['version','input','endpoint','processes','median_ms','min_ms','max_ms'])
    for v in ['base','parent','combined']:
        trials=[a for k,a in data.items() if k.endswith('-'+v)]
        assert len(trials)==4
        for kind in ['mouse','touch']:
            for i,metric in [(2,'command callback'),(3,'first draw')]:
                times=[median(g[i] for g in a['gestures'] if g[0]==kind)/1000 for a in trials]
                w.writerow([v,kind,metric,4,median(times),min(times),max(times)])
with (root/'actions.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['trial','input','action','callback_ms','draw_ms','old_revision','new_revision','public_projection_sha256'])
    for trial,v in data.items():
        for kind,action,callback,draw,a,b,sha in v['gestures']:
            w.writerow([trial,kind,action,callback/1000,draw/1000,a,b,sha])
with (root/'actions-by-type.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['version','input','action','processes','median_ms','min_ms','max_ms'])
    for rev in ['base','parent','combined']:
        for kind in ['mouse','touch']:
            for action in ['flag','unflag']:
                per_process=[]
                for trial,v in data.items():
                    if not trial.endswith('-'+rev): continue
                    times=[g[3]/1000 for g in v['gestures'] if g[:2]==[kind,action]]
                    assert len(times)==2
                    per_process.append(median(times))
                w.writerow([rev,kind,action,len(per_process),median(per_process),min(per_process),max(per_process)])
