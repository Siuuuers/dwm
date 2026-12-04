import json
from pathlib import Path
from statistics import median
observed={}
for line in Path(__file__).with_name('result.log').read_text().splitlines():
    if line.startswith('PAIR '):
        pair,key,trial,time=json.loads(line[5:])
        group=observed.setdefault(key,{})
        assert (pair,trial) not in group
        group[pair,trial]=time
assert len(observed)==7
for key,g in observed.items():
    assert len(g)==16
    b=[g[p,False] for p in range(8)]
    t=[g[p,True] for p in range(8)]
    print(key,round(median(b),2),round(median(t),2),sum(y<x for x,y in zip(b,t)),'of 8 faster')
