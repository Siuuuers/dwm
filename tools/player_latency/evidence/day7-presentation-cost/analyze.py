import csv
from pathlib import Path
from statistics import median
from report import records, trial

def split_draw(path):
    events,=records(path,'TIMELINE')
    scene,frame=next((t,f) for label,t,f in events if label=='scene.changed')
    pre,= [t for label,t,f in events if label=='frame.pre_draw' and f==frame and t>=scene]
    post,= [t for label,t,f in events if label=='frame.drawn' and f==frame and t>=pre]
    return scene,pre,post

def report(host):
    rows=[]
    for i in range(12):
        if host=='windows':
            lang='en' if i<6 else 'dual'
            prefix=f'-{i%6}-{1 if i<6 else 2}.log'
            left,right='base'+prefix,'three'+prefix
        else:
            lang='dual' if i%4 in (1,2) else 'en'
            left,right=f'{i}-plain.log',f'{i}-probe.log'
        left,right=(Path(host,name) for name in (left,right))
        a,b=trial(left),trial(right)
        assert a[:3]==b[:3] and a[0]==lang
        assert not any(label=='frame.pre_draw' for label,*_ in records(left,'TIMELINE')[0])
        scene,pre,post=split_draw(right)
        m=b[3]
        parts=[m['Load click to dispatch'],m['Dispatch to scene change'],pre-scene,post-pre,m['Load to drawn caption']-post]
        assert pre-scene+post-pre==m['Scene change to first draw']
        click,= [t for label,t,_ in records(right,'TIMELINE')[0] if label=='load.click']
        assert sum(parts)+click==m['Load to drawn caption']
        rows.append([lang,i,*[t/1000 for t in parts],100*(pre-scene)/(post-scene),a[3]['Load to drawn caption']/1000,m['Load to drawn caption']/1000])
    labels=['dispatch','dispatch to scene change','scene change to pre-draw','pre-draw to post-draw','post-draw to caption','percent of first draw interval before pre-draw','ordinary slot Load to caption','probed slot Load to caption']
    with Path(host,'phases.csv').open('w') as out:
        w=csv.writer(out);w.writerow(['lang','pair',*labels]);w.writerows(rows)
    for lang in ('en','dual'):
        rs=[r for r in rows if r[0]==lang]
        for j,label in enumerate(labels,2):
            print(host,lang,label,round(median(r[j] for r in rs),2))
        print(host,lang,'pre-draw preparation largest segment',sum(r[4]==max(r[2:7]) for r in rs),'of',len(rs))
if __name__=='__main__':
    for host in ('windows','linux'):
        report(host)
