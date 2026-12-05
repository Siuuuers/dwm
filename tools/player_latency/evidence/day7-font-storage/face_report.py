from pathlib import Path
from statistics import median
from report import records
import csv
rows=[]
reference=None
for i in range(8):
    for v in ('original','woff'):
        p=Path('font',f'{i}-{v}.log')
        assert 'SCRIPT ERROR' not in p.read_text()
        row,=records(p,'FACE')
        load,name,shape,*state=row
        assert state[:2]==['Source Han Sans HC',44853] and len(state[-1])==16
        if reference is None:reference=state
        assert state==reference
        rows.append([i,v,load/1000,name/1000,shape/1000,(load+name+shape)/1000])
with open('font/timings.csv','w') as f:
    w=csv.writer(f);w.writerow(['pair','encoding','load','first family query','measure text','total ms']);w.writerows(rows)
for k,label in enumerate(['resource load','first family query','measure text','total'],2):
    a,b=([r[k] for r in rows if r[1]==v] for v in ('original','woff'))
    print('headless',label,round(median(a),3),round(median(b),3),sum(y<x for x,y in zip(a,b)),len(a))
