import json,sys,base64,zipfile,io
from pathlib import Path

directory=Path(sys.argv[1])
sha=sys.argv[2]
lines=(directory/'receipts.log').read_text().splitlines()
build=[json.loads(l[6:]) for l in lines if l.startswith('BUILD ')]
assert [r['commit'] for r in build]==['86604a57b7b52f82a42046539766ea36ff4fe3f6',sha] and build[0]['executable']==build[1]['executable']
steps=json.loads((directory/'steps.json').read_text())['jobs'][0]['steps']
assert any(s['name']=='Measure the two packaged revisions' and s['conclusion']=='success' for s in steps)
archive=zipfile.ZipFile(io.BytesIO(base64.b64decode(''.join(l[7:] for l in lines if l.startswith('ROWZIP ')),validate=True)))
for route,new in [('day1','empty'),('dual','dual'),('full','full')]:
    for pair in range(1,7):
        for v,src in [('base','base'),('draft','candidate')]:
            name=next(n for n in archive.namelist() if n.split('/')[-1]==f'{route}-{src}-{pair}.log')
            (directory/f'{v}-{new}-{pair}.log').write_text(archive.read(name).decode('utf-8-sig'))
access=[json.loads(l[7:]) for l in lines if l.startswith('ACCESS ')]
(directory/'access.json').write_text(json.dumps(access,ensure_ascii=False,indent=2)+'\n')
if any(s['name']=='Verify native save drawer actions' and s['conclusion']=='success' for s in steps):
    assert len(access)==16
    for r in access:assert r['invokable']==1 and len(r['labels'])==9 and r['expected']==r['labels'] and r['target'] in r['labels']
