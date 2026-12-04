from pathlib import Path
import json
from statistics import median
root=Path(__file__).parent
values={}
proof=None
for v in ('base','reuse'):
    for pair in range(1,9):
        lines=(root/f'{v}-day7-{pair}.log').read_text().splitlines()
        rows=[json.loads(l[8:]) for l in lines if l.startswith('HISTORY ')]
        assert [r['trial'] for r in rows]==[0,1,2,3] and 'Verified original manual slot bytes' in lines
        for r in rows:
            content=[r[k] for k in ('line','rows','scroll','text_hash','pixels')]
            if proof is None:proof=content
            assert proof==content and content[1]==47
        values[v,pair]=[rows[0]['open_ms'],median(r['open_ms'] for r in rows[1:])]
for i in (0,1):
    a,b=([values[v,n][i] for n in range(1,9)] for v in ('base','reuse'))
    print(json.dumps(dict(open=('first','repeat')[i],baseline=median(a),combined=median(b),faster_pairs=sum(y<x for x,y in zip(a,b)),pairs=8,paired_deltas_ms=[round(y-x,3) for x,y in zip(a,b)])))
