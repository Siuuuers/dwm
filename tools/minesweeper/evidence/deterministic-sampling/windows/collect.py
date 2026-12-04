import zipfile
from pathlib import Path
import json
folder=Path(__file__).parent
assert json.loads((folder/'run.json').read_text())['conclusion']=='success'
with zipfile.ZipFile(folder/'job.zip') as archive:
    path=next(p for p in archive.namelist() if '/' in p and p.endswith('_Compare board sampling.txt'))
    log=archive.read(path).decode('utf-8-sig').splitlines()
by={}
for line in log:
    _,_,s=line.partition(' ')
    if s.startswith('START_SAMPLE '):
        _,spec,probe=s.split()
        key=(spec,probe)
        assert key not in by
        by[key]=[]
    elif s.startswith(('RNG ','PUBLIC_TIME ','SLICE_TIMES ')):
        by[key].append(s)
assert len(by)==36
for (spec,probe), records in by.items():
    assert len(records)=={'sampling':5,'public':12,'actions':6}[probe]
    (folder/probe).mkdir(exist_ok=True)
    (folder/probe/(spec+'.log')).write_text('\n'.join(records)+'\n')
