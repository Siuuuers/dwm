from pathlib import Path
from statistics import median
import json,csv
p=Path(__file__).resolve().parent;rows=[]
for i in range(1,5):
 pair=[]
 for v in ['base','three']:
  lines=(p/'idle'/f'{v}-{i}.log').read_text().splitlines()
  assert 'Verified original manual slot bytes' in lines and not [l for l in lines if l.startswith(('ERROR:','SCRIPT ERROR:'))]
  loaded,mem,n=json.loads(next(l[12:] for l in lines if l.startswith('IDLE_MEMORY ')))
  assert loaded==(v=='three')
  pair.append(next(l for l in lines if l.startswith('OUTCOME ')))
  rows.append([i,v,loaded,mem/1048576,int(n)])
 assert pair[0]==pair[1]
with (p/'idle-memory.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow(['pair','variant','loaded','engine_static_MiB','resources']);w.writerows(rows)
for v in ['base','three']:print(v,[median(r[c] for r in rows if r[1]==v) for c in [3,4]])
