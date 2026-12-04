import json, zipfile
from pathlib import Path
d=Path(__file__).resolve().parent
run=json.loads((d/'run.json').read_text())
assert run['conclusion']=='success' and run['headSha']==(d/'head.sha').read_text().strip()
with zipfile.ZipFile(d/'job.zip') as z:
    lines=z.read(next(k for k in z.namelist() if '/' in k and k.endswith('_Compare first reveal.txt'))).decode('utf-8-sig').splitlines()
out={}
for raw in lines:
    s=raw.partition(' ')[2]
    if s.startswith('START_REVEAL action-'):
        key=s.split('action-')[1]
        assert key not in out
        out[key]=[]
    elif s.startswith(('FIRST_DRAW ','FLAG ','ADOPT ','RETURNED ','VERIFIED_REVEAL ')):
        out[key].append(s)
assert len(out)==16
for key,records in out.items():
    assert len(records)==(18 if key.split('-')[0] in ('base','trial') else 15) and records[-1]=='VERIFIED_REVEAL action-'+key
    (d/(key+'.log')).write_text('\n'.join(records)+'\n')
