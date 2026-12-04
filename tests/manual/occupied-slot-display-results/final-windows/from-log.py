import json
from pathlib import Path
from itertools import product
root=Path(__file__).resolve().parent
steps=json.loads((root/'steps.json').read_text())['jobs'][0]['steps']
assert any(s['name']=='Measure the two packaged revisions' and s['conclusion']=='success' for s in steps)
lines=(root/'records.log').read_text().splitlines()
builds=[json.loads(l[6:]) for l in lines if l.startswith('BUILD ')]
assert [r['commit'] for r in builds]==['86604a57b7b52f82a42046539766ea36ff4fe3f6','d37284ae4f960e7067b554e6e5ff683c29b22479']
assert builds[0]['executable']==builds[1]['executable']
expected=[f'SAMPLE {route} {version} {pair}' for pair in range(1,7) for version in (('base','candidate') if pair%2 else ('candidate','base')) for route in ('day1','day7','full')]
assert [l for l in lines if l.startswith('SAMPLE ')]==expected
for header in expected:
    _, route, version, pair=header.split()
    i=lines.index(header)+1
    chunk=lines[i:i+5]
    assert [l.split(' ',1)[0] for l in chunk]==['DRAWER']*4+['LOOKUP']
    if route!='day1':chunk.append('Verified original manual slot bytes')
    (root/f"{'draft' if version=='candidate' else version}-{route.replace('day','')}-{pair}.log").write_text('\n'.join(chunk)+'\n')
access=[json.loads(l[7:]) for l in lines if l.startswith('ACCESS ')]
assert [(r['locale'],r['version'],r['trial']) for r in access]==list(product(('en','dual'),('base','draft'),range(4)))
for r in access:
    assert r['labels']==r['expected'] and len(r['labels'])==9 and r['back']==1
    assert r['labels']==next(x['labels'] for x in access if x['locale']==r['locale'])
(root/'access.json').write_text(json.dumps(access,indent=2)+'\n')
