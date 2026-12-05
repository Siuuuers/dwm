from pathlib import Path
from statistics import median
from collections import defaultdict
from math import ceil
from report import records,trial
import csv

rows=[]
for i in range(4):
    pair=[]
    for variant in ('base','three'):
        p=Path('trace',f'dual-{i}-{variant}.log')
        lang,state,pixels,metrics=trial(p)
        assert lang=='dual'
        samples,=records(p,'LOADER_SAMPLES')
        [_,login,ready,drawer,_],=records(p,'LOGIN')
        assert samples[0][0]<=login<ready<=drawer
        times=defaultdict(int)
        gaps=[]
        for (t,phase,path,index),end in zip(samples,[s[0] for s in samples[1:]]+[drawer]):
            a,b=max(t,login),min(end,ready)
            if end>login:gaps.append((end-max(t,login))/1000)
            if b<=a:continue
            if path:
                name=Path(path).name
                if name.endswith('RestoreParticipant.gd') or name=='RestoreParticipantScripts.gd':
                    group='Restore script requests'
                elif name in ['DialogicBridge.gd','GameState.gd','SceneRouter.gd']:
                    group=name
                elif name=='DesktopRuntimeScripts.gd':
                    group='Grouped desktop script request'
                else:
                    group='Other active requests'
            else:
                group='No active request'
            times[group]+=b-a
        assert sum(times.values())==ready-login
        pair.append((state,pixels))
        for name in ['Restore script requests','Grouped desktop script request','DialogicBridge.gd','GameState.gd','SceneRouter.gd','Other active requests','No active request']:
            rows.append((i,variant,name,times[name]/1000))
        rows.append((i,variant,'Longest observed interval',max(gaps)))
        rows.append((i,variant,'p95 observed interval',sorted(gaps)[ceil(.95*len(gaps))-1]))
        rows.append((i,variant,'Login to runtime ready',metrics['Early login to runtime ready']/1000))
    assert pair[0]==pair[1]
with open('trace/paired.csv','w') as f:
    w=csv.writer(f);w.writerow(['pair','variant','metric','ms']);w.writerows(rows)
for name in dict.fromkeys(r[2] for r in rows):
    variants=[[r[3] for r in rows if r[1]==v and r[2]==name] for v in ['base','three']]
    print(name,*(round(median(group),2) for group in variants))
