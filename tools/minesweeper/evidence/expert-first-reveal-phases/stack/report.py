from pathlib import Path
from statistics import median
import json
root=Path(__file__).resolve().parent
def rows(f,label):
    return [json.loads(s.partition(' ')[2]) for s in f.read_text().splitlines() if s.startswith(label+' ')]
def facts(f):
    first,=rows(f,'FIRST_DRAW');first.pop('dispatch');first.pop('draw')
    assert 'Verified original manual slot bytes' in f.read_text() and 'RETURNED line.Day1.011' in f.read_text()
    flags=[r[5:] for r in rows(f,'FLAG')]
    assert len(flags)==8
    return first, flags
reference=facts(root.parent/'base-1.log')
timings={}
for key in ('base','both'):
    times=[]
    for i in range(1,7):
        f=root/f'{key}-{i}.log'
        assert facts(f)==reference
        phases,=rows(f,'PHASES')
        assert sum(phases[:3])==phases[3]
        times.append([n/1000 for n in phases])
    timings[key]=times
    print(key,'dispatch, post-dispatch to pre-draw, pre- to post-draw, total ms',[round(median(c),2) for c in zip(*times)])
print('4-draft stack faster than 2-draft stack in N of six pairs', [sum(b[i]<a[i] for a,b in zip(timings['base'],timings['both'])) for i in range(4)])
f=root/'pixels/both-1.log'
assert facts(f)==reference and rows(f,'DETAIL')[0][5:]==rows(root.parent/'detail/base-1.log','DETAIL')[0][5:]
print('First-reveal panel pixels and all cell accessibility labels and descriptions match original.')
