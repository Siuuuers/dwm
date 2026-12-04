from pathlib import Path
import json,io,base64,zipfile
p=Path(__file__).resolve().parent
lines=(p/'receipts.log').read_text().splitlines()
builds=[json.loads(l[6:]) for l in lines if l.startswith('BUILD ')]
assert [(r['version'],r['commit']) for r in builds]==[('base','86604a57b7b52f82a42046539766ea36ff4fe3f6'),('parent','a9960af92c591ba0a1c35c1d2cbb316fb31d2a17'),('draft','58a4291c2288d871b3e19c59809709610e841686')]
assert len({r['executable'] for r in builds})==1
zipdata=base64.b64decode(''.join(l[7:] for l in lines if l.startswith('ROWZIP ')),validate=True)
with zipfile.ZipFile(io.BytesIO(zipdata)) as z:
 for route,src in [('empty','day1'),('full','full'),('dual','dual')]:
  for n in range(1,7):
   for v in ('base','parent','draft'):
    member,=[x for x in z.namelist() if Path(x).name==f'{src}-{v}-{n}.log']
    (p/f'{v}-{route}-{n}.log').write_text(z.read(member).decode('utf-8-sig'))
access=[json.loads(l[7:]) for l in lines if l.startswith('ACCESS ')]
(p/'access.json').write_text(json.dumps(access,ensure_ascii=False,indent=2)+'\n')
assert len(access)==16
assert all(r['invokable']==1 and len(r['labels'])==9 and r['expected']==r['labels'] for r in access)
for locale in ('en','dual'):
 byversion=[[r['target'] for r in access if r['locale']==locale and r['version']==v] for v in ('base','draft')]
 assert byversion[0]==byversion[1] and len(set(byversion[0]))==2 and len(byversion[0])==4
