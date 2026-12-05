from pathlib import Path
import json,statistics
p=Path(__file__).resolve().parent
data={'base':[],'three':[]}
for v,rows in data.items():
 for i in range(1,5):
  lines=(p/f'matched-{v}-{i}.log').read_text().splitlines()
  assert 'ROUTE_DONE' in lines and lines[-1]=='Verified original manual slot bytes'
  traces=[json.loads(l[11:]) for l in lines if l.startswith('THEME_WORK ')]
  rows.append([sum(r[j+1]-r[j] for r in traces)/1000 for j in range(7)])
for i,label in enumerate(['build caption theme','configure transport rail','update fields and self-talk','apply story fonts','configure speech status','configure history','apply canvas theme and layout']):
 a,b=([row[i] for row in rows] for rows in data.values())
 print(label,'baseline and candidate median ms',round(statistics.median(a),3),round(statistics.median(b),3),'faster',sum(x>y for x,y in zip(a,b)),'of 4')
