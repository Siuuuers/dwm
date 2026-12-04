from pathlib import Path
from statistics import median
import json
w=Path(__file__).resolve().parent
def records(p,kind):
    return [json.loads(s.partition(' ')[2]) for s in p.read_text().splitlines() if s.startswith(kind+' ')]
def outcome(p):
    first,=records(p,'FIRST_DRAW'); first.pop('dispatch'); first.pop('draw')
    flags=records(p,'FLAG')
    assert len(flags)==8 and 'RETURNED line.Day1.011' in p.read_text()
    return first,[r[5:] for r in flags]
reference=outcome(w.parent/'base-1.log')
samples={}
for v in ('base','pair','rng','full'):
    blocks=[]
    for i in range(1,5):
        f=w/f'expert-{v}-{i}.log'
        assert outcome(f)==reference
        assert f'VERIFIED_REVEAL action-expert-{v}-{i}' in f.read_text()
        phases,=records(f,'PHASES')
        assert sum(phases[:3])==phases[3] and min(phases)>0
        flags=records(f,'FLAG')
        blocks.append([t/1000 for t in phases]+[median(r[4] for r in flags if r[0] in ids)/1000 for ids in ([2,4,6],[3,5,7])])
    samples[v]=blocks
    print(v,'reveal dispatch / to pre-draw / pre- to post-draw / total; repeat flag and unflag total ms',[round(median(c),2) for c in zip(*blocks)])
for variant in ('pair','rng','full'):
    for baseline in (('base','pair') if variant!='pair' else ('base',)):
        print(variant,'faster than',baseline,'in N of four blocks',[sum(b[i]<a[i] for a,b in zip(samples[baseline], samples[variant])) for i in range(6)])
print('All sixteen Windows first reveals and their 128 subsequent flag/unflag outcomes matched the Linux baseline.')
