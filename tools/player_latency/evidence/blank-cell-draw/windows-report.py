import json,runpy,shutil
from pathlib import Path
from zipfile import ZipFile
r=Path(__file__).resolve().parent
dest=r/'windows'
dest.mkdir(exist_ok=True)
with ZipFile(r/'windows-logs.zip') as z:
    name=next(n for n in z.namelist() if n.endswith('_Measure rendered cell draws.txt'))
    lines=z.read(name).decode('utf-8-sig').splitlines()
records=[]
for line in lines:
    if 'DRAW_TRIAL {' not in line: continue
    record=json.loads(line.split('DRAW_TRIAL ',1)[1]);records.append(record['trial'])
    (dest/(record['trial']+'.json')).write_text(json.dumps(record['result'],indent=2)+'\n')
assert len(set(records))==len(records)==20
shutil.copy(r/'report.py',dest/'report.py')
runpy.run_path(str(dest/'report.py'),run_name='__main__')
