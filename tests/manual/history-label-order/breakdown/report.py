import json
from pathlib import Path
from statistics import median
folder=Path(__file__).parent
stages=json.loads((folder/'stages.json').read_text())
out={}
for lang in ['en','dual']:
    hits=[]
    for n in (1,2,3):
        lines=(folder/f'{lang}-{n}.log').read_text().splitlines()
        a=[json.loads(l[7:]) for l in lines if l.startswith('DETAIL ')]
        assert len(a)==1 and len(a[0])==len(stages) and 'Verified original manual slot bytes' in lines
        hits.append(a[0])
    out[lang]={k:round(median(c)/1000,3) for k,c in zip(stages,zip(*hits))}
print(json.dumps(out,indent=2))
