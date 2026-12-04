import re,sys
from pathlib import Path
from zipfile import ZipFile
r=Path(__file__).resolve().parent
with ZipFile(r/'windows.zip') as z:
    text=z.read(next(n for n in z.namelist() if n.endswith('_Time rendered cell clicks.txt'))).decode('utf-8-sig')
trials={};trial=None
for line in text.splitlines():
    marker=re.search(r'CELL_TRIAL (\d+-(base|draft|parent))\s*$',line)
    if marker:
        trial=marker[1];trials[trial]=[]
    elif trial:
        line=re.sub(r'^\S+Z\s+', '',line)
        trials[trial].append(line)
assert len(trials)==12
(r/'windows').mkdir(exist_ok=True)
for key,lines in trials.items():
    (r/'windows'/(key+'.log')).write_text('\n'.join(lines)+'\n')
