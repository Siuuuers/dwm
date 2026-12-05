import json
from pathlib import Path
p=Path(__file__).resolve().parent
views=[]
for v in ('base','three'):
 for i in (1,2):
  lines=(p/f'{v}-{i}.log').read_text().splitlines()
  assert 'ROUTE_DONE' in lines and lines[-1]=='Verified original manual slot bytes'
  view,=[json.loads(l[12:]) for l in lines if l.startswith('STATUS_VIEW ')]
  print(v,i,view);views.append(view)
assert all(v==views[0] for v in views)
