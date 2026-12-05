from pathlib import Path
from statistics import median
from collections import Counter
import csv
from report import trial,records

def compare(host):
    rows=[]
    coverage=Counter()
    for i in range(12):
        if host=='windows':
            lang='ja' if i<6 else 'dual'
            suffix=f'-{i%6}-{1 if i<6 else 2}.log'
            files=['base'+suffix,'three'+suffix]
        else:
            lang='dual' if i%4 in (1,2) else 'ja'
            files=[f'{i}-full.log',f'{i}-omit.log']
        pair=[]
        for name,v in zip(files,['full','omit']):
            f=Path(host,name)
            mode,state,pixels,m=trial(f)
            assert mode==lang
            (cached,index,actual,rare),=records(f,'COVERAGE')
            assert (index>=0)==(v=='full')
            if v=='full': assert rare==[1,0,0]
            else: assert rare[0]==0
            coverage[(lang,v,cached,index,tuple(rare))]+=1
            pair.append((state,pixels,actual))
            events,=records(f,'TIMELINE')
            scene,frame=next((t,n) for k,t,n in events if k=='scene.changed')
            pre,=[t for k,t,n in events if k=='frame.pre_draw' and n==frame]
            m['Scene change to pre-draw']=pre-scene
            for metric in ['Load to drawn caption','Scene change to pre-draw','Early login to drawn caption','Engine start through restored caption']:
                rows.append((lang,i,v,metric,m[metric]/1000))
        assert pair[0]==pair[1],files
    with Path(host,'timings.csv').open('w') as f:
        w=csv.writer(f);w.writerow(['mode','pair','build','metric','ms']);w.writerows(rows)
    for lang in ('ja','dual'):
        for key in dict.fromkeys(r[3] for r in rows):
            a,b=([r[4] for r in rows if r[0]==lang and r[2]==v and r[3]==key] for v in ('full','omit'))
            print(host,lang,key,round(median(a),2),round(median(b),2),sum(y<x for x,y in zip(a,b)),len(a))
    print(host,'rare character results',dict(coverage))
if __name__=='__main__':
    import sys
    for host in sys.argv[1:] or ('linux','windows'):compare(host)
