from pathlib import Path
from statistics import median
from report import records,trial
import csv

import sys
host=sys.argv[1] if len(sys.argv)>1 else 'gallery'
variants=('original','gated') if host=='gate-gallery' else ('ordinary','skipgallery')
rows=[]
for i in range(6):
    pair=[]
    for v in variants:
        name=('base' if v=='ordinary' else 'three')+f'-{i}-2.log' if host=='windows' else f'{i}-{v}.log'
        p=Path(host,name)
        lang,state,pixels,metrics=trial(p)
        assert lang=='dual'
        [home,click,drawn,label,spoken,focused],=records(p,'GALLERY_VISIT')
        _,login,ready,drawer,_=records(p,'LOGIN')[0]
        assert login<ready<=drawer<=home<click<drawn and label and label==spoken and isinstance(focused,bool)
        pair.append((state,pixels,label,spoken,focused))
        for key,val in [('Gallery click to draw',drawn-click),('Log In through Gallery draw',drawn-login),('Log In through subsequent restored caption',metrics['Early login to drawn caption']),('Subsequent slot Load to caption',metrics['Load to drawn caption'])]:
            rows.append((i,v,key,val/1000))
    assert pair[0]==pair[1]
with open(Path(host,'gallery.csv'),'w') as f:
    out=csv.writer(f);out.writerow(['pair','variant','metric','ms']);out.writerows(rows)
for key in dict.fromkeys(r[2] for r in rows):
    a,b=([r[3] for r in rows if r[1]==v and r[2]==key] for v in variants)
    print(key,round(median(a),2),round(median(b),2),sum(y<x for x,y in zip(a,b)),len(a))
