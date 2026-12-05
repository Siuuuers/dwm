from pathlib import Path
from statistics import median
from report import records,trial
import csv

def compare(host):
    rows=[]
    for i in range(12):
        if host=='windows':
            lang='ja' if i<6 else 'dual'
            suffix=f'-{i%6}-{1 if i<6 else 2}.log'
            names=['base'+suffix,'three'+suffix]
        else:
            lang='dual' if i%4 in (1,2) else 'ja'
            names=[f'{i}-otf.log',f'{i}-woff.log']
        check=[]
        for name,variant in zip(names,['OTTO','wOFF']):
            p=Path(host,name)
            found,state,pixels,m=trial(p)
            assert found==lang
            (kind,size,family,chars),=records(p,'PACKED_FONT')
            assert kind==variant and size=={'OTTO':16519524,'wOFF':13753676}[kind] and family=='Source Han Sans HC'
            check.append((state,pixels,family,chars))
            timeline,=records(p,'TIMELINE')
            scene,frame=next((t,f) for k,t,f in timeline if k=='scene.changed')
            pre,=[t for k,t,f in timeline if k=='frame.pre_draw' and f==frame]
            m['Scene change to pre-draw']=pre-scene
            for metric in ('Load to drawn caption','Scene change to pre-draw','Early login to drawn caption','Engine start through restored caption'):
                rows.append([lang,i,variant,metric,m[metric]/1000])
        assert check[0]==check[1]
    with Path(host,'timings.csv').open('w') as f:
        w=csv.writer(f);w.writerow(['mode','pair','encoding','metric','ms']);w.writerows(rows)
    for lang in ('ja','dual'):
        for metric in dict.fromkeys(r[3] for r in rows):
            a,b=([r[4] for r in rows if r[0]==lang and r[2]==v and r[3]==metric] for v in ('OTTO','wOFF'))
            print(host,lang,metric,round(median(a),2),round(median(b),2),sum(y<x for x,y in zip(a,b)),len(a))
if __name__=='__main__':
    import sys
    for host in sys.argv[1:] or ('linux','windows'):compare(host)
