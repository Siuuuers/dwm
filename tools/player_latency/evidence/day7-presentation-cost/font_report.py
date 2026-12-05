from collections import Counter
import csv
from pathlib import Path
from statistics import median
from report import records,trial
from analyze import split_draw

rows=[]
resources=[]
controls={lang:trial(Path(p))[:3] for lang,p in [('en','linux/0-plain.log'),('dual','linux/1-plain.log'),('ja','fonts/ja-control.log')]}
for i in range(6):
    for lang in ('en','ja','dual'):
        p=Path('fonts',f'{i}-{lang}.log')
        state=trial(p)
        assert state[:3]==controls[lang] and state[0]==lang
        scene,pre,post=split_draw(p)
        configs,=records(p,'CONFIGS')
        calls=[t for inputs,t in configs if scene<=t[0]<t[-1]<=pre]
        assert len(calls)==len(configs)==1
        stamps,=calls
        steps,=records(p,'FONT_STEPS')
        times=Counter()
        for name,a,b in steps:
            us=max(0,min(b,stamps[1])-max(a,stamps[0]))
            if us:
                resources.append((i,lang,name,us))
                key='other font file' if name.startswith('face ') else name
                times[key]+=us
        total=stamps[1]-stamps[0]
        assert sum(times.values())<=total
        times['font operations after theme before pre-draw']=sum(max(0,min(b,pre)-max(a,stamps[1])) for _,a,b in steps)
        times['Latin pixel font after theme before pre-draw']=sum(max(0,min(b,pre)-max(a,stamps[1])) for name,a,b in steps if name.endswith('fusion-pixel-10px-proportional-latin.res'))
        times['theme build']=total
        times['caption configuration']=stamps[-1]-stamps[0]
        times['Load to caption']=state[3]['Load to drawn caption']
        for key in ('other font file','DejaVu fallback','HK fallback','assign fallbacks','theme build','caption configuration','font operations after theme before pre-draw','Latin pixel font after theme before pre-draw','Load to caption'):
            rows.append((i,lang,key,times[key]/1000))
with open('fonts/stages.csv','w') as f:
    w=csv.writer(f);w.writerow(['block','language','stage','ms']);w.writerows(rows)
with open('fonts/files.csv','w') as f:
    w=csv.writer(f);w.writerow(['block','language','operation','us']);w.writerows(resources)
for key in dict.fromkeys(r[2] for r in rows):
    print(key,*(round(median(r[3] for r in rows if r[2]==key and r[1]==lang),3) for lang in ('en','ja','dual')))
