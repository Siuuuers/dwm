import json,zipfile
from pathlib import Path
d=Path(__file__).resolve().parent
run=json.loads((d/'run.json').read_text())
assert run['conclusion']=='success' and run['headSha']==(d/'head.sha').read_text().strip()
with zipfile.ZipFile(d/'job.zip') as z:
    lines=z.read(next(k for k in z.namelist() if '/' in k and k.endswith('_Compare first reveal.txt'))).decode('utf-8-sig').splitlines()
out={}
for raw in lines:
    s=raw.partition(' ')[2]
    if s.startswith('START_ADOPT '):
        key=s.split()[1];assert key not in out;out[key]=[]
    elif s.startswith(('ADOPT ','VERIFIED_ADOPT ')):
        out[key].append(s)
assert len(out)==8
for key,rows in out.items():
    assert len(rows)==4 and rows[-1]=='VERIFIED_ADOPT '+key
    (d/(key+'.log')).write_text('\n'.join(rows)+'\n')
