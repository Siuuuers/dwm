from pathlib import Path
from statistics import median
import csv,json,re,sys
p=Path(__file__).resolve().parent
def read(log,tag):return [json.loads(x[len(tag)+1:]) for x in log if x.startswith(tag+' ')]
def write(file,headers,rows):
 with (p/file).open('w',newline='') as f:
  w=csv.writer(f);w.writerow(headers.split());w.writerows(rows)
rows=[];ready=[];summary=[]
for host in sys.argv[1:] or ['linux','windows']:
 d=p if host=='linux' else p/'windows'
 for i in range(6):
  for r in [1,2]:
   pair=[]
   for v in ['base','three']:
    log=(d/f'{v}-{i}-{r}.log').read_text().splitlines();pair.append(read(log,'FOCUS'))
    cache=read(log,'CACHE');assert len(cache)==len(read(log,'TIMING'))==10
    for (action,loaded,active,cached),(k,cpu,draw) in zip(cache,read(log,'TIMING')):
     assert action==k
     rows.append([host,i,r,v,k,loaded,active,cached,cpu/1000,draw/1000])
     if k=='minesweeper':ready.append([host,i,r,v,loaded,active,cached,cpu/1000,draw/1000])
   assert len(pair[0])==3 and pair[0]==pair[1],(host,i,r,'focus')
 for j in range(1,7):
  pair=[];stats=[]
  for v in ['base','three']:
   rd=p/'restored' if host=='linux' else p/'restored/windows'
   log=(rd/f'{v}-{j}.log').read_text().splitlines()
   assert not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in log) and 'Verified original manual slot bytes' in log
   visits=read(log,'COMPUTER');assert [x['trial'] for x in visits]==[0,1,2] and all(x['surface']=='challenge' for x in visits)
   pair.append([read(log,'OUTCOME'),[[r[k] for k in ['line','surface','focus','launchers','detail']] for r in visits]])
   t={k:float(next(l.split()[1] for l in log if l.startswith(k+' ')))/1000 for k in ['LOAD_US','LOAD_AND_PANEL_US']}
   t['first_challenge_ms']=visits[0]['draw']/1000
   for label,b,n in read(log,'MEMORY'):
    t[label+'_static_MiB']=b/(1024*1024);t[label+'_resource_count']=n
   stats.append(t)
  assert pair[0]==pair[1],(host,j,'Day 7')
  for k,a in stats[0].items():summary.append([host,j,k,a,stats[1][k],stats[1][k]-a])
write('cache.csv','host order repeat variant action loader_ready active_path engine_cached dispatch_ms draw_ms',rows)
write('mine-ready.csv','host order repeat variant loader_ready active_path engine_cached dispatch_ms draw_ms',ready)
write('restore-pairs.csv','host pair metric control candidate paired_change',summary)
out=[]
for h,k in sorted({(r[0],r[2]) for r in summary}):
 rs=[r for r in summary if r[0]==h and r[2]==k];out.append([h,k,*[round(median([r[j] for r in rs]),4) for j in (3,4,5)],sum(r[5]<0 for r in rs)])
write('restore-summary.csv','host metric control candidate paired_change candidate_lower_pairs',out)
