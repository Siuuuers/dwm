import csv
import json
import sys
from pathlib import Path
from statistics import median
from route import load

def records(path,key):
    return [json.loads(line.split(' ',1)[1]) for line in path.read_text().splitlines() if line.startswith(key+' ')]

def trial(path):
    language, state, metrics = load(path,durable=True)
    pixels=records(path,'LEAF')
    assert [leaf[0] for leaf in pixels]==(['Caption','SecondaryCaption'] if language=='dual' else ['Caption'])
    assert all(len(leaf[2])==64 for leaf in pixels)
    timeline,=records(path,'TIMELINE')
    scene,frame=next((t,f) for label,t,f in timeline if label=='scene.changed')
    end=next(t for label,t,f in timeline if label=='frame.drawn' and f==frame and t>=scene)
    metrics['Scene change to first draw']=end-scene
    return language,state,pixels,metrics

def report(system):
    directory=Path(system)
    data=[]
    for lang,number in [('en',1),('dual',2)] if system=='windows' else [('en',1)]:
        for i in range(6):
            left,right=[directory/f'{v}-{i}-{number}.log' for v in ('base','three')] if system=='windows' else [directory/f'en-{i+1}-{v}.log' for v in ('original','candidate')]
            a,sa,pa,ma=trial(left)
            b,sb,pb,mb=trial(right)
            assert a==b==lang and sa==sb and pa==pb,(left,right,pa,pb)
            for metric in ma:
                data.append([lang,i,metric,ma[metric]/1000,mb[metric]/1000,(ma[metric]-mb[metric])/1000])
    with (directory/'paired.csv').open('w') as stream:
        out=csv.writer(stream)
        out.writerow(['mode','pair','metric','control_ms','candidate_ms','paired_saving_ms'])
        out.writerows(data)
    for lang in sorted(set(row[0] for row in data)):
        for metric in ['Load to drawn caption','Scene change to first draw','Engine start to drawn title','Engine start through restored caption','Auto click to drawn state']:
            group=[row for row in data if row[0]==lang and row[2]==metric]
            med=[median(row[ix] for row in group) for ix in (3,4,5)]
            print(system,lang,metric,*(round(value,2) for value in med),round(med[0]/med[1],3),sum(row[5]>0 for row in group),len(group))
for host in sys.argv[1:] or ['linux','windows']:
    report(host)
