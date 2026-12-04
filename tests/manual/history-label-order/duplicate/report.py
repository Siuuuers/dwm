import json
from statistics import median
from pathlib import Path
p=Path(__file__).parent
for lang in ('en','dual'):
    proofs=set()
    samples={}
    for i in range(1,7):
        for v in ('a','b'):
            lines=(p/f'{v}-{lang}-{i}.log').read_text().splitlines()
            assert 'Verified original manual slot bytes' in lines
            a=[json.loads(l[8:]) for l in lines if l.startswith('HISTORY ')]
            assert [r['trial'] for r in a]==[0,1,2,3]
            proofs.update((r['line'],r['rows'],r['scroll'],r['text_hash'],r['pixels']) for r in a)
            samples[v,i]=[a[0]['open_ms'],median(r['open_ms'] for r in a[1:])]
    assert len(proofs)==1
    for ix,op in enumerate(('first','repeat')):
        a,b=([samples[v,i][ix] for i in range(1,7)] for v in ('a','b'))
        d=[round(y-x,3) for x,y in zip(a,b)]
        print(json.dumps(dict(route=lang,opening=op,a_ms=median(a),b_ms=median(b),same_build_deltas=d,median_absolute_difference=median(abs(x) for x in d))))
