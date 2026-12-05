from pathlib import Path
import csv,json,re
p=Path(__file__).resolve().parent
def items(log,tag):return [json.loads(l[len(tag)+1:]) for l in log if l.startswith(tag+' ')]
checks=[]
for order in [0,2]:
 pair=[]
 for v in ['base','three']:
  log=(p/'pixels'/f'{v}-{order}.log').read_text().splitlines()
  assert 'ROUTE_DONE' in log and not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in log)
  state,=items(log,'BOARD');assert len(state[0])==2 and state[1] and state[2]['board']
  pair.append([state,*[items(log,k) for k in ['FOCUS','OUTCOME','CONTROLS']]])
  checks.append([order,v,*[h for rect,h in state[0]]])
 assert pair[0]==pair[1],order
with (p/'pixels.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow(['order','variant','app_pixels','footer_pixels']);w.writerows(checks)
for v in ['base','three']:
 t=(p/'checks'/f'{v}.log').read_text();assert 'All tests passed' in t and not re.search(r'^(?:SCRIPT ERROR:|ERROR:)',t,re.M)
