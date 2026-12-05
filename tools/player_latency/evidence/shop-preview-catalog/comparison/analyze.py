"""Compare identical fresh Day 1 shop visits, with one observation per process."""
from pathlib import Path
from statistics import median
import csv,json,re,sys
p=Path(__file__).resolve().parent
def lines(f):return f.read_text().splitlines()
def records(log,tag):return [json.loads(s[len(tag)+1:]) for s in log if s.startswith(tag+' ')]
def validate(log):
 assert 'SHOP_BROWSE_DONE' in log
 assert not [s for s in log if s.startswith(('ERROR:', 'SCRIPT ERROR:')) and s!='ERROR: Parameter "synth" is null.']
 catalog,=records(log,'CATALOG')
 keys,pages,selected=catalog
 assert len(keys)==8 and pages==1 and selected==keys[0]
 cards=records(log,'CARD')
 expected=(keys[1:]+keys[:1])*2
 assert [s[0] for s in cards]==expected
 for key,name,desc,quantity,price,buy,focus,scroll in cards:
  assert name and quantity=='1' and price and name in buy and focus.startswith(name+', ') and scroll==0
 timings=[s for s in records(log,'TIMING') if s[0].startswith('card_')]
 assert [s[0] for s in timings]==['card_'+k for k in expected]
 return (records(log,'LAUNCHER'),records(log,'APP'),catalog,cards),timings
def write(name,headers,rows):
 with (p/name).open('w',newline='') as f:
  w=csv.writer(f);w.writerow(headers.split());w.writerows(rows)
samples=[];summary=[];reference=None
for host in sys.argv[1:] or ['linux','windows']:
 d=p if host=='linux' else p.parent/'windows'
 vals={}
 for i in range(1,7):
  for v in ('base','guard'):
   state,times=validate(lines(d/f'{v}-{i}.log'))
   if reference is None: reference=state
   assert state==reference
   for j,(key,dispatch,draw) in enumerate(times):
    samples.append([host,i,v,j+1,key,dispatch,draw])
   for n,k in enumerate(['dispatch','draw'],1):
    vals[i,v,k]=median([a[n]/1000 for a in times])
 for k in ['dispatch','draw']:
  a,b=[[vals[i,v,k] for i in range(1,7)] for v in ['base','guard']]
  summary.append([host,k,round(median(a),3),round(median(b),3),round(median([y-x for x,y in zip(a,b)]),3),sum(y<x for x,y in zip(a,b))])
write('samples.csv','host pair variant visit item dispatch_us draw_us',samples)
write('summary.csv','host metric baseline_ms candidate_ms paired_change_ms faster_pairs',summary)
if (p/'audit-guard.log').exists() and (p/'tests-guard.log').exists():
 all_audit=[];tests=[]
 for v in ['base','guard']:
  log=lines(p/f'audit-{v}.log');assert validate(log)[0]==reference
  audit=records(log,'AUDIT');assert len(audit)==16
  all_audit.append(audit)
  s=(p/f'tests-{v}.log').read_text()
  assert 'All tests passed' in s and not re.search(r'^(?:SCRIPT ERROR:|ERROR:)',s,re.M)
  tests.append([v,re.search(r'Passing Tests\s+(\d+)',s)[1],re.search(r'Asserts\s+(\d+)',s)[1]])
 assert all([(a[0],a[2]) for a in all_audit[0]]==[(a[0],a[2]) for a in run] for run in all_audit)
 assert all(len(a[2])==8 for run in all_audit for a in run)
 write('draw-counts.csv','variant visit item card_draw_signals',[[v,i+1,key,sum(counts.values())] for v,run in zip(('base','guard'),all_audit) for i,(key,counts,hashes) in enumerate(run)])
 write('tests.csv','variant tests assertions',tests)
