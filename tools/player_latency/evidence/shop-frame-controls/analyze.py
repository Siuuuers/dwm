from pathlib import Path
import json,csv,sys
from statistics import median
from collections import defaultdict
p=Path(__file__).resolve().parent
def read(log,tag):
 return [json.loads(l[len(tag)+1:]) for l in log if l.startswith(tag+' ')]
ref=(p/'reference.txt').read_text().splitlines()
keys,_,start=read(ref,'CATALOG')[0]
expected={r[0]:r[1:] for r in read(ref,'CARD')}
orders=[['change','repeat','idle'],['repeat','idle','change'],['idle','change','repeat'],['change','idle','repeat'],['idle','repeat','change'],['repeat','change','idle']]
groups={};samples=[];phases=defaultdict(list)
hosts=sys.argv[1:] or ['linux','windows','phases']
for h in hosts:
 d={'linux':p,'windows':p/'windows','phases':p/'phases'}[h]
 for i,order in enumerate(orders):
  log=(d/f'base-{i}.log').read_text().splitlines()
  assert 'SHOP_BROWSE_DONE' in log and not [l for l in log if l.startswith(('ERROR:','SCRIPT ERROR:')) and not (h!='windows' and l=='ERROR: Parameter "synth" is null.')],(h,i)
  for k in ['APP','LAUNCHER','CATALOG']:assert read(ref,k)==read(log,k)
  v=read(log,'VISIT');assert len(v)==48
  trace=read(log,'TRACE')
  assert len(trace)==(48 if h=='phases' else 0)
  selected=start;tmp=defaultdict(list);stage=defaultdict(list)
  for j,(idx,action,prior,key,dispatch,draw,*state) in enumerate(v):
   assert idx==i and action==order[j%3] and prior==selected
   if action=='change':selected=keys[(1+j//3)%8];assert selected!=prior
   assert selected==key and state==expected[key] and draw>=dispatch>=0
   tmp[action,'dispatch'].append(dispatch/1000);tmp[action,'draw'].append(draw/1000)
   if trace:
    assert trace[j][:2]==[action,key]
    for method,(n,us) in trace[j][2].items():assert n>0 and us>=0
    stage[action].append(trace[j][2])
   else:samples.append([h,i+1,j+1,action,key,dispatch,draw])
  for (a,k),vals in tmp.items():
   assert len(vals)==16;groups[h,i,a,k]=median(vals)
  for a,trials in stage.items():
   for method in sorted({m for t in trials for m in t}):
    rows=[t.get(method,[0,0]) for t in trials]
    phases[a,method].append([i,median([v[0] for v in rows]),median([v[1] for v in rows])])
def write(file,cols,rows):
 with (p/file).open('w',newline='') as f:
  w=csv.writer(f);w.writerow(cols.split());w.writerows(rows)
write('samples.csv','host process visit action card dispatch_us draw_us',samples)
summary=[];diff=[]
for h in [x for x in hosts if x!='phases']:
 for k in ['dispatch','draw']:
  vals={a:[groups[h,i,a,k] for i in range(6)] for a in orders[0]}
  for a,vs in vals.items():summary.append([h,k,a,round(median(vs),4)])
  for a in ('idle','repeat'):
   delta=[x-y for x,y in zip(vals['change'],vals[a])]
   diff.append([h,k,a,round(median(delta),4),sum(x>0 for x in delta)])
write('summary.csv','host metric action median_ms',summary)
write('paired.csv','host metric control median_change_minus_control_ms change_slower_processes',diff)
if 'phases' in hosts:
 rows=[]
 for (action,method),vs in sorted(phases.items()):
  by={i:(n,us) for i,n,us in vs}
  all_six=[by.get(i,(0,0)) for i in range(6)]
  rows.append([action,method,median([v[0] for v in all_six]),median([v[1] for v in all_six])])
 write('phases.csv','action method median_calls median_inclusive_us',rows)
