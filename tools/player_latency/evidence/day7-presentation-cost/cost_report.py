from pathlib import Path
from statistics import median
from collections import Counter
import csv
from report import trial,records
from analyze import split_draw

stages=['build caption theme','configure transport rail','store settings','layout self-talk','apply story fonts','configure speech status','configure history','prepare canvas','assign canvas theme','retire input and layout stack','queue redraws']
def summarize(host):
    rows=[]
    calls=[]
    for i in range(12):
        if host=='windows':
            lang='en' if i<6 else 'dual'
            tail=f'-{i%6}-{1 if i<6 else 2}.log'
            names=['base'+tail,'three'+tail]
        else:
            lang='dual' if i%4 in (1,2) else 'en'
            names=[f'{i}-plain.log',f'{i}-probe.log']
        plain,timed=(Path(host,f) for f in names)
        a,b=trial(plain),trial(timed)
        assert a[:3]==b[:3] and a[0]==lang
        assert records(plain,'CONFIGS')==[[]]
        configs,=records(timed,'CONFIGS')
        scene,pre,post=split_draw(timed)
        sums=Counter()
        count=0
        for n,(inputs,stamps) in enumerate(configs):
            assert len(stamps)==len(stages)+1 and stamps==sorted(stamps)
            if stamps[-1]<=scene or stamps[0]>=pre: continue
            count+=1
            for stage,start,end in zip(stages,stamps,stamps[1:]):
                sums[stage]+=max(0,min(pre,end)-max(scene,start))
            calls.append((lang,i,n,*inputs,stamps[0],stamps[-1]))
        assert count>0
        total=sum(sums.values())
        assert total<=pre-scene
        rows.append([lang,i,count,total/1000,*[sums[k]/1000 for k in stages],a[3]['Load to drawn caption']/1000,b[3]['Load to drawn caption']/1000])
    labels=['configuration calls','configuration ms',*stages,'ordinary Load to caption','timed Load to caption']
    with Path(host,'stages.csv').open('w') as f:
        w=csv.writer(f);w.writerow(['language','pair',*labels]);w.writerows(rows)
    with Path(host,'calls.csv').open('w') as f:
        w=csv.writer(f);w.writerow(['language','pair','ordinal','locale','percent','palette','high_contrast','colour','large_targets','day','font_style','dating_overlay','metrics_changed','first_mount','start_us','end_us']);w.writerows(calls)
    for lang in ('en','dual'):
        rs=[r for r in rows if r[0]==lang]
        print(host,lang,'call counts',[r[2] for r in rs])
        for k,label in enumerate(labels[1:],3):
            print(host,lang,label,round(median(r[k] for r in rs),3))
if __name__=='__main__':
    import sys
    for host in sys.argv[1:] or ('linux','windows'):
        summarize(host)
