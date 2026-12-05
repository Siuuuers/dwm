from pathlib import Path
from statistics import median
import json
p=Path(__file__).resolve().parent
def analyze(files):
 records=[]
 for f in files:
  lines=f.read_text().splitlines();assert 'ROUTE_DONE' in lines and 'Verified original manual slot bytes' in lines
  row,=[json.loads(l[9:]) for l in lines if l.startswith('TIMELINE ')]
  marks={k:t for k,t,_ in row}
  interval=marks['publish.narrative']-marks['frontier.end']
  start,end=marks['frontier.end'],marks['publish.narrative']
  mount=max(0,min(end,marks['mount.end'])-max(start,marks['mount.begin']))
  vals=[(k,t) for k,t,_ in row if start<=t<end and k in ('validate.call','validate.ok')]
  assert len(vals)%2==0
  validate=0
  for (a,t),(b,T) in zip(vals[::2],vals[1::2]):
   assert a=='validate.call' and b=='validate.ok'
   validate+=T-t
  records.append([interval,mount,validate,marks['confirm.emit']-marks['confirm.capture'],len(vals)//2])
 assert len(records)==6
 for name,values in zip(['Frontier return to publication ms','Layout mounting overlap ms','Validation time in interval ms','Confirm capture to emit ms','Validations in interval'],zip(*records)):
  print(name,round(median(values)/(1 if name.startswith('Validations') else 1000),3))
analyze(sorted(p.glob('trace-*.log')))
