from pathlib import Path
from statistics import median
from collections import Counter
import csv
from report import trial,records

import sys
host=sys.argv[1] if len(sys.argv)>1 else 'linux'
variants=['ordinary','skipgallery'] if host=='windows' else ['ordinary','skipgallery','skipboth']
if host=='gate': variants=['original','gated']
rows=[]
overlaps={variant:Counter() for variant in variants}
for i in range(6):
    reference=None
    for variant in variants:
        name=('base' if variant=='ordinary' else 'three')+f'-{i}-1.log' if host=='windows' else f'{i}-{variant}.log'
        path=Path(host,name)
        lang,state,pixels,route=trial(path)
        assert lang=='dual'
        if reference is None:
            reference=(state,pixels)
        assert reference==(state,pixels)
        (elapsed,items),=records(path,'INDEXER_COST')
        assert len(items)==27 and items[0][0].endswith('/Audio/index.gd' if host=='windows' else '/WaitInput/index.gd')
        samples,=records(path,'LOADER_SAMPLES')
        _,login,ready,drawer,_=records(path,'LOGIN')[0]
        assert samples[0][0]<=login<ready<=drawer and samples[-1][0]<=drawer
        intervals=[(end[0]-max(login,start[0]),start,end) for start,end in zip(samples,samples[1:]+[[drawer,'drawer','',-1]]) if end[0]>login]
        (attach,start,end),=[row for row in intervals if row[1][3]==4 and row[2][3]==5]
        observed=(start[2],end[2])
        overlaps[variant][observed]+=1
        route.update({'Dialogic attachment frame':attach,'Longest sampled interval':max(r[0] for r in intervals),'Indexer discovery':elapsed,'First module script load':items[0][2]})
        for name in ('First module script load','Indexer discovery','Dialogic attachment frame','Longest sampled interval','Early login to drawn drawer','Early login to drawn caption','Engine start through restored caption','Load to drawn caption'):
            rows.append((i,variant,name,route[name]/1000))
with open(Path(host,'direct.csv'),'w') as f:
    out=csv.writer(f);out.writerow(['block','variant','metric','ms']);out.writerows(rows)
for variant in variants:
    print(variant,'request at attachment boundaries',dict(overlaps[variant]))
for name in dict.fromkeys(r[2] for r in rows):
    groups=[[r[3] for r in rows if r[2]==name and r[1]==v] for v in variants]
    print(name,*(round(median(g),2) for g in groups),*(sum(x<y for x,y in zip(g,groups[0])) for g in groups[1:]))
