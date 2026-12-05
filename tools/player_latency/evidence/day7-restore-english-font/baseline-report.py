from pathlib import Path
from statistics import median
import csv
import json
from route import load

def leaves(path):
    return [json.loads(x.split(' ',1)[1]) for x in path.read_text().splitlines() if x.startswith('LEAF ')]

directory=Path('goal-baseline')
rows=[]
for pair in range(1,9):
    lang='dual' if pair%4 in (2,3) else 'en'
    paths=[directory/f'{lang}-{pair}-{v}.log' for v in ('original','candidate')]
    control,candidate=[load(p,durable=True) for p in paths]
    assert control[0]==candidate[0]==lang
    state=control[1]
    new=candidate[1]
    assert state[4][0]==new[4][0]==new[4][1]
    assert state[4][1] in ('',new[4][1])
    # #746 adds an explicit reference to the same base layout. Compare the actual mounted scene and layers.
    state[4][1]=new[4][1]
    assert state==new,(paths,state,new)
    assert leaves(paths[0])==leaves(paths[1]) and len(leaves(paths[0]))==(2 if lang=='dual' else 1)
    for k,x in control[2].items():
        y=candidate[2][k]
        rows.append((pair,lang,k,x/1000,y/1000,(x-y)/1000))
with (directory/'paired.csv').open('w') as f:
    w=csv.writer(f);w.writerow(['pair','mode','metric','baseline_ms','seven_drafts_ms','paired_saving_ms']);w.writerows(rows)
for lang in ('en','dual'):
    for metric in ('Load to drawn caption','Engine start to drawn title','Engine start through restored caption','Auto click to drawn state'):
        group=[r for r in rows if r[1:3]==(lang,metric)]
        meds=[median(r[n] for r in group) for n in (3,4,5)]
        print(lang,metric,*(round(x,2) for x in meds),round(meds[0]/meds[1],3),sum(r[5]>0 for r in group),len(group))
