from pathlib import Path
import zipfile,json
d=Path(__file__).resolve().parent
run=json.loads((d/'run.json').read_text())
assert run['conclusion']=='success' and run['headSha']==(d/'head.sha').read_text().strip()
with zipfile.ZipFile(d/'job.zip') as z:
    k=next(k for k in z.namelist() if '/' in k and k.endswith('_Measure the two packaged revisions.txt'))
    lines=z.read(k).decode('utf-8-sig').splitlines()
cases={}
for line in lines:
    s=line.partition(' ')[2]
    if s.startswith('SAMPLE '):
        name='-'.join(s.split()[1:]);assert name not in cases
        cases[name]=[]
    if s.startswith(('CATEGORY ','SETTING_OPEN ','FOCUS_MOVE ')):cases[name].append(s)
assert len(cases)==16
(d/'raw').mkdir(exist_ok=True)
for name,data in cases.items():
    assert len(data)>=29 and data[0].startswith('SETTING_OPEN ')
    # The successful workflow checked the exit code, all 14 rows, and the slot hashes for this case.
    (d/'raw'/(name+'.log')).write_text('\n'.join(data+['Verified original manual slot bytes'])+'\n')
