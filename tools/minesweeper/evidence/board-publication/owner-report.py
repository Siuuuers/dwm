from pathlib import Path
import json
from statistics import median
root=Path(__file__).resolve().parent
def records(p,tag):
    return [json.loads(s[len(tag)+1:]) for s in p.read_text().splitlines() if s.startswith(tag+' ')]
def middle(rows):return [median(col) for col in zip(*rows)]
for variant in ['base','trial']:
    owner=[];val=[]
    for folder,n,tag,target in [('owner',3,'OWNER',owner),('validation',2,'VALIDATION',val)]:
        for i in range(1,n+1):
            p=root/folder/f'{variant}-{i}.log'
            reference=root/'action'/f'{variant}-{i}.log'
            assert [r[5:] for r in records(p,'FLAG')]==[r[5:] for r in records(reference,'FLAG')]
            assert 'RETURNED line.Day1.011' in p.read_text() and 'Verified original manual slot bytes' in p.read_text()
            rows=records(p,tag)
            assert [r[0] for r in rows]==list(range(12))
            if folder=='owner':
                assert all(len(r[1])==7 and len(r[2])==2 for r in rows)
                target.append([r[1]+r[2] for r in rows])
            else:
                assert all(len(r[1])==2 and r[2] for r in rows)
                target.append([r[1] for r in rows])
    for parity,act in enumerate(['flag','unflag']):
        print(variant,act,'median microseconds, request shape / ledger lookup / receipt verify / state read and checks / reducer / build input / apply; nested prepare / commit')
        print(middle([middle(r[2+parity::2]) for r in owner]))
        print('Snapshot validation at prepare / commit (separate observation)',middle([middle(r[2+parity::2]) for r in val]))
print('Two equal inputs to the scene snapshot validator on each of 48 commands across 4 launches. Equality was checked on entry against a deep copy of the first snapshot and excluded from validation timings.')
