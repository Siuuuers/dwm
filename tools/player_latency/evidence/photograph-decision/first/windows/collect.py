import json,zipfile
from pathlib import Path
p=Path(__file__).resolve().parent
r=json.loads((p/'run.json').read_text())
assert r['headSha']==(p/'head.sha').read_text().strip() and r['conclusion']=='success'
with zipfile.ZipFile(p/'job.zip') as z:
    f=next(f for f in z.namelist() if '/' in f and f.endswith('_Compare story choices.txt'))
    logs=z.read(f).decode('utf-8-sig').splitlines()
out={}
for raw in logs:
    s=raw.partition(' ')[2]
    if s.startswith('START_CHOICE '):
        k=s.split()[1]
        out[k]=[]
    elif s.startswith(('CACHE ','CHOICE ','Asserts ','VERIFIED_CHOICE ','AUTHORED_SELF_TALK_CHOICES_COMPLETED')):out[k].append(s)
assert len(out)==8
for k,data in out.items():
    assert data[-1]=='VERIFIED_CHOICE '+k and len([s for s in data if s.startswith('CHOICE ')])==2
    (p/(k+'.log')).write_text('\n'.join(data)+'\n')
