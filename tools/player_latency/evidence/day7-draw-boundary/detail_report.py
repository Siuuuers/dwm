import csv
from pathlib import Path
from statistics import median
from analyze import split_draw
from report import records,trial

def union(intervals):
    total=0
    end=0
    for a,b in sorted(intervals):
        total+=max(0,b-max(a,end))
        end=max(end,b)
    return total

rows=[]
for i in range(8):
    lang='dual' if i%4 in (1,2) else 'en'
    path=Path('detail',f'{i}-{lang}.log')
    expected=trial(Path('linux',f'{i}-plain.log'))[:3]
    assert trial(path)[:3]==expected
    scene,pre,post=split_draw(path)
    spans,=records(path,'SPANS')
    clipped=[(name,max(a,scene),min(b,pre)) for name,a,b in spans if max(a,scene)<min(b,pre)]
    assert clipped
    combined=union((a,b) for _,a,b in clipped)
    values={'scene change to pre-draw':pre-scene,'inside any timed method':combined,'outside timed methods':pre-scene-combined}
    for prefix in ('caption','style','bridge','rail','art'):
        values[prefix]=union((a,b) for name,a,b in clipped if name.split('.')[0]==prefix)
    for name in sorted(set(n for n,_,_ in spans)):
        values[name]=union((a,b) for n,a,b in clipped if n==name)
    for name,v in values.items():rows.append((lang,i,name,v/1000))
with open('detail/spans.csv','w') as f:
    w=csv.writer(f);w.writerow(['language','run','method or group','ms']);w.writerows(rows)
for lang in ('en','dual'):
    for name in ('scene change to pre-draw','inside any timed method','outside timed methods','caption','style','bridge','rail','art','caption._layout_stack'):
        values=[r[3] for r in rows if r[0]==lang and r[2]==name]
        if values:print('detail',lang,name,round(median(values),2))
