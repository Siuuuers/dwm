from pathlib import Path
from statistics import median
import json
def records(lines,tag):
    return [json.loads(line[len(tag):]) for line in lines if line.startswith(tag)]
for occupancy in (1,7):
    values = {}
    expected = {}
    for version in ('base','candidate'):
        values[version]=[]
        for launch in (1,2,3):
            lines=Path('samples',f'7-{occupancy}-{version}-{launch}.log').read_text().splitlines()
            drawer,save,resume=[records(lines,tag) for tag in ('DRAWER ','SAVE ','RESTORED ')]
            assert len(drawer)==len(save)==len(resume)==4
            for i,(d,s,r) in enumerate(zip(drawer,save,resume)):
                key=(launch,i)
                semantics=(d['slots'],s['focus'],s['selected'],s['accessible'],s['line'],r)
                assert expected.setdefault(key,semantics)==semantics
            values[version].append([median(x['draw'] for x in drawer),median(x['dispatch'] for x in save),median(x['draw'] for x in save)])
    for i,name in enumerate(('drawer','dispatch','confirmation')):
        b=[r[i] for r in values['base']]
        t=[r[i] for r in values['candidate']]
        print(occupancy,name,round(median(b)/1000,2),round(median(t)/1000,2),'faster pairs',sum(y<x for x,y in zip(b,t)))
