import json,re,zipfile
from pathlib import Path
root=Path(__file__).resolve().parent
assert json.loads((root/'run.json').read_text())['conclusion']=='success'
with zipfile.ZipFile(root/'job.zip') as z:
    entry=next(n for n in z.namelist() if n.startswith('title/5_Measure'))
    lines=z.read(entry).decode('utf-8-sig').splitlines()
samples={}
for line in lines:
    _,_,message=line.partition(' ')
    if message.startswith("SAMPLE "):
        _,case,variant,pair=message.split()
        key=f"{case}-{variant}-{pair}"
        assert key not in samples
        samples[key]=[]
    elif message.startswith(("DRAWER ","SAVE ","RESTORED ")):
        samples[key].append(message)
assert len(samples)==12
(root/'samples').mkdir(exist_ok=True)
for key,records in samples.items():
    assert len(records)==12
    (root/'samples'/f'{key}.log').write_text('\n'.join(records)+'\n')
