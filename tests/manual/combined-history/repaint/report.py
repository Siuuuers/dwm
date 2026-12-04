from pathlib import Path
import json
from statistics import median
folder=Path(__file__).parent
proof=None
values={}
for v in ('joint','experiment'):
    for pair in range(1,6):
        lines=(folder/f'{v}-{pair}.log').read_text().splitlines()
        assert 'Verified original manual slot bytes' in lines
        rows=[json.loads(l[8:]) for l in lines if l.startswith('HISTORY ')]
        assert [r['trial'] for r in rows]==[0,1,2,3]
        for row in rows:
            identity=[row[k] for k in ('line','rows','scroll','text_hash','pixels')]
            if proof is None: proof=identity
            assert identity==proof and row['rows']==94
        for key in ('dispatch_ms','open_ms'):
            values[v,pair,'first',key]=rows[0][key]
            values[v,pair,'repeat',key]=median(row[key] for row in rows[1:])
out=[]
for k in ('dispatch_ms','open_ms'):
    for op in ('first','repeat'):
        a,b=([values[v,pair,op,k] for pair in range(1,6)] for v in ('joint','experiment'))
        out.append(dict(metric=k,opening=op,joint=median(a),experiment=median(b),wins=sum(y<x for x,y in zip(a,b)),paired_deltas_ms=[round(y-x,3) for x,y in zip(a,b)]))
print(json.dumps(out,indent=2))
