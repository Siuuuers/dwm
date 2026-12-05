import json,statistics
from pathlib import Path
p=Path(__file__).resolve().parent
ref=None; groups={'base':[],'three':[]}
for v,measurements in groups.items():
 for i in range(1,5):
  lines=(p/f'{v}-{i}.log').read_text().splitlines()
  assert 'ROUTE_DONE' in lines and lines[-1]=='Verified original manual slot bytes'
  rows=[json.loads(l[7:]) for l in lines if l.startswith('VISUAL ')]
  assert [r[0] for r in rows]==['ordinary','skip','auto','disabled'] and len(set(r[2] for r in rows))==4
  if ref is None:ref=rows
  assert ref==rows,(v,i)
  times=[int(l[11:]) for l in lines if l.startswith('PROJECTION ')]
  assert len(times)==16
  measurements.append(statistics.median(times[1:])/12000)
for v,data in groups.items():print(v,'median ms per projected state change',round(statistics.median(data),3))
print('Matched pixels, geometry and accessible control states across four modes in eight processes')
