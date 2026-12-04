import json
import pathlib
import re
from zipfile import ZipFile
root=pathlib.Path(__file__).resolve().parent
with ZipFile(root/'gha.zip') as archive:
    def read_step(name):
        logs=[n for n in archive.namelist() if n.endswith('_'+name+'.txt')]
        assert len(logs)==1, logs
        return archive.read(logs[0]).decode('utf-8-sig')
    build=read_step('Measure the two packaged revisions')
    values=[json.loads(r) for r in re.findall(r'BUILD (\{[^\r\n]+\})',build)]
    assert [v['commit'] for v in values]==['86604a57b7b52f82a42046539766ea36ff4fe3f6','a1199ce84ab9b6e1d9a56d238aef75f6ba6fb4ae']
    assert values[0]['executable']==values[1]['executable']
    (root/'windows-builds.json').write_text(json.dumps(values,indent=2)+'\n')
    native=read_step('Verify native save drawer actions')
    rows=[json.loads(r) for r in re.findall(r'ACCESS (\{[^\r\n]+\})',native)]
    (root/'windows-access.json').write_text(json.dumps(rows,indent=2)+'\n')
job=json.loads((root/'windows-steps.json').read_text())
assert job['conclusion']=='success' and job['headSha']=='6c841fbb2c1d06ae71ed653dd42c9af7d8548365'
assert any(s['name']=='Measure the two packaged revisions' and s['conclusion']=='success' for s in job['jobs'][0]['steps'])
samples={}
for raw in build.splitlines():
    line=raw.partition('Z ')[2]
    if line.startswith('SAMPLE '):
        _,route,version,pair=line.split()
        key=(route,version,int(pair))
        assert key not in samples
        samples[key]=[]
    elif line.startswith(('DRAWER ','LOOKUP ')):
        samples[key].append(line)
assert list(samples)==[(r,v,p) for p in range(1,7) for v in (('base','candidate') if p%2 else ('candidate','base')) for r in ('day1','day7','full')]
for (route,version,pair),rows in samples.items():
    assert [r.split()[0] for r in rows]==['DRAWER']*4+['LOOKUP']
    if route!='day1': rows.append('Verified original manual slot bytes')
    route={'day1':'1','day7':'7','full':'full'}[route]
    version='draft' if version=='candidate' else version
    (root/'windows'/f'{version}-{route}-{pair}.log').write_text('\n'.join(rows)+'\n')
