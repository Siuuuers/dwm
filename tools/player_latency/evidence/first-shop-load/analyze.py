from pathlib import Path
import json,csv,sys
from statistics import median
from collections import defaultdict
p=Path(__file__).resolve().parent
r=Path(sys.argv[1])
surface=lambda lines:[x for x in lines if x.startswith(('LAUNCHER ','APP ','OUTCOME '))]
reference=surface((r/'reference.log').read_text().splitlines())
def timing(lines):
 assert surface(lines)==reference and not any(x.startswith(('SCRIPT ERROR:','ERROR:')) for x in lines)
 _,dispatch,drawn,=next(j for x in lines if x.startswith('TIMING ') and (j:=json.loads(x[7:]))[0]=='shop')
 return dict(dispatch=dispatch,after_dispatch=drawn-dispatch,click_to_draw=drawn)
pairs=defaultdict(dict)
with (p/'samples.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow(['cohort','host','variant','pair','phase','milliseconds'])
 def emit(c,h,v,i,d):
  for k,t in d.items():
   pairs[c,h,k][v,i]=t/1000;w.writerow([c,h,v,i,k,t/1000])
 for host in ['linux','windows']:
  for v,file in [('base','base'),('revised','desktop')]:
   for i in range(1,7):
    emit('unmodified',host,v,i,timing((r/'desktop'/host/f'{file}-{i}.log').read_text().splitlines()))
 for v in ['base','revised']:
  for i in range(1,5):
   lines=(p/f'{v}-{i}.log').read_text().splitlines();d=timing(lines)
   phases=[(x.split()[1],int(x.split()[2])) for x in lines if x.startswith('SHOP_STAGE ')]
   assert len(phases)==11 and phases[-1][0]=='shown'
   for (start,t),(end,u) in zip(phases,phases[1:]):d[start+' to '+end]=u-t
   emit('instrumented','linux',v,i,d)
with (p/'summary.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow(['cohort','host','phase','baseline_ms','revised_ms','paired_change_ms','slower_pairs','pairs'])
 for (c,h,k),d in pairs.items():
  n=len(d)//2;a=[d['base',i] for i in range(1,n+1)];b=[d['revised',i] for i in range(1,n+1)];ds=[y-x for x,y in zip(a,b)]
  w.writerow([c,h,k,*[round(median(vals),2) for vals in (a,b,ds)],sum(t>0 for t in ds),n])
with (p/'loader-state.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow(['variant','pair','loader_phase','active_resource','pending_resources','dispatch_ms','click_to_draw_ms'])
 for v in ['base','revised']:
  for i in range(1,5):
   lines=(p/'loader'/f'{v}-{i}.log').read_text().splitlines();d=timing(lines)
   state,=[json.loads(x[12:]) for x in lines if x.startswith('SHOP_LOADER ')]
   active,pending,phase=state
   w.writerow([v,i,phase,active,json.dumps(pending),d['dispatch']/1000,d['click_to_draw']/1000])
