from pathlib import Path
from statistics import median
from report import records,trial
import csv

rows=[]
for i in range(4):
    pair=[]
    for variant in ('base','three'):
        p=Path('trace',f'dual-{i}-{variant}.log')
        lang,state,pixels,metrics=trial(p)
        assert lang=='dual'
        spans,=records(p,'FONT_SPANS')
        timeline,=records(p,'TIMELINE')
        scene,frame=next((t,f) for label,t,f in timeline if label=='scene.changed')
        draw=next(t for label,t,f in timeline if label=='frame.drawn' and f==frame)
        loads={}
        for path,start,end,cached in spans:
            if 'source-han-' not in path or not (scene<=start<=end<=draw):
                continue
            face=Path(path).name
            assert face not in loads and not cached,(face,cached)
            loads[face]=(end-start)/1000
        assert len(loads)==2 and all(any(code in k for k in loads) for code in ('-jp-','-hc-')),spans
        pair.append((state,pixels,loads))
    a,b=pair
    assert a[:2]==b[:2]
    for f in sorted(a[2]):
        x,y=a[2][f],b[2][f]
        rows.append([i,f,x,y,x-y])
with open('trace/paired.csv','w') as f:
    w=csv.writer(f);w.writerow(['pair','resource','original_ms','candidate_ms','saving_ms']);w.writerows(rows)
for face in sorted({r[1] for r in rows}):
    subset=[r for r in rows if r[1]==face]
    print(face,*(round(median(r[n] for r in subset),2) for n in [2,3,4]),sum(r[4]>0 for r in subset),'/',len(subset))
for i in range(2):
    states=[]
    for v in ('base','three'):
        p=Path('trace',f'en-{i}-{v}.log')
        lang,state,pixels,_=trial(p)
        assert lang=='en'
        states.append((state,pixels))
        spans,=records(p,'FONT_SPANS')
        assert len(spans)>0
        hits=[r for r in spans if 'source-han-' in r[0]]
        print('English trace',i,v,'Source Han calls between Load and caption draw',len(hits))
    assert states[0]==states[1]
