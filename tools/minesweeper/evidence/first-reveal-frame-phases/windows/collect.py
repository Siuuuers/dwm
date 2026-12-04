import json,zipfile
from pathlib import Path
d=Path(__file__).parent
assert json.loads((d/'run.json').read_text())['conclusion']=='success'
with zipfile.ZipFile(d/'job.zip') as z:
    log=z.read(next(n for n in z.namelist() if '/' in n and n.endswith('_Compare first reveal.txt'))).decode('utf-8-sig')
records={}
for line in log.splitlines():
    _,_,s=line.partition(' ')
    if s.startswith('START_REVEAL '):
        key=s.split()[1];assert key not in records;records[key]=[]
    elif s.startswith(('PHASE ','FIRST_DRAW ','RETURNED ','VERIFIED_REVEAL ')):
        records[key].append(s)
assert len(records)==24
for k,rows in records.items():
    m,v,i=k.split('-')
    assert len(rows)==(4 if m=='profile' else 3) and rows[-1]=='VERIFIED_REVEAL '+k
    (d/m).mkdir(exist_ok=True)
    (d/m/(v+'-'+i+'.log')).write_text('\n'.join(rows)+'\n')
