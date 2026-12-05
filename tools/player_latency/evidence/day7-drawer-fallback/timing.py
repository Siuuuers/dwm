import csv
from pathlib import Path
from statistics import median
from report import records,trial

def summarize(host):
    rows=[]
    observations=[]
    for i in range(12):
        if host=='windows':
            dwell=i>=6
            pair=i%6
            suffix=f'-{pair}-{2 if dwell else 1}.log'
            files=['base'+suffix,'three'+suffix]
        else:
            dwell=i%4 in (1,2)
            pair=i
            files=[f'{i}-plain.log',f'{i}-probe.log']
        states=[]
        for variant,name in zip(('ordinary','prefetch'),files):
            p=Path(host,name)
            lang,state,pixels,metrics=trial(p)
            assert lang=='dual'
            states.append((state,pixels))
            (at_drawer,at_load,delay),=records(p,'FONT_REQUEST')
            assert isinstance(at_drawer,bool) and isinstance(at_load,bool)
            assert not at_drawer or at_load
            if variant=='ordinary': assert not at_drawer and not at_load
            _,press,ready,drawer,_=records(p,'LOGIN')[0]
            samples,=records(p,'LOADER_SAMPLES')
            in_drawer=[s[0] for s in samples if s[0]>=drawer]
            if dwell:
                assert len(in_drawer)>1 and drawer<=in_drawer[0]<in_drawer[-1]<=drawer+delay
                metrics['Longest sampled interval from drawer draw']=max(b-a for a,b in zip([drawer]+in_drawer,in_drawer))
            else: assert not in_drawer
            observations.append((dwell,pair,variant,at_drawer,at_load))
            metrics['Drawer draw to Load']=delay
            scene,frame=next((t,f) for label,t,f in records(p,'TIMELINE')[0] if label=='scene.changed')
            pre,=[t for label,t,f in records(p,'TIMELINE')[0] if label=='frame.pre_draw' and f==frame]
            metrics['Scene change to pre-draw']=pre-scene
            for label in ['Early login to drawn drawer','Drawer draw to Load','Load to drawn caption','Scene change to pre-draw','Early login to drawn caption','Engine start through restored caption','Longest sampled interval from drawer draw']:
                if label in metrics: rows.append((dwell,pair,variant,label,metrics[label]/1000))
        assert states[0]==states[1]
    for fname,header,data in [('route',['pause','pair','build','metric','ms'],rows),('readiness',['pause','pair','build','ready_at_drawer','ready_at_load'],observations)]:
        with Path(host,fname+'.csv').open('w') as f:
            w=csv.writer(f);w.writerow(header);w.writerows(data)
    for pause in (False,True):
        nums=[r for r in observations if r[0]==pause and r[2]=='prefetch']
        print(host,'pause' if pause else 'immediate','font owned by loader at drawer and Load',sum(r[3] for r in nums),sum(r[4] for r in nums),'of',len(nums))
        for label in dict.fromkeys(r[3] for r in rows if r[0]==pause):
            a,b=([r[4] for r in rows if r[0]==pause and r[3]==label and r[2]==v] for v in ('ordinary','prefetch'))
            print(label,round(median(a),2),round(median(b),2),sum(y<x for x,y in zip(a,b)),len(a))
if __name__=='__main__':
    import sys
    for host in sys.argv[1:] or ('windows','linux'):summarize(host)
