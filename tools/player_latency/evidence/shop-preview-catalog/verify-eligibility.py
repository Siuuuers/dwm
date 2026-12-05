from pathlib import Path
import json,csv,re
from statistics import median
p=Path(__file__).resolve().parent
rows=[];sums=[];ref={};samples={}
for i in range(1,7):
 for v in ['base','guard']:
  lines=(p/'eligibility'/f'{v}-{i}.log').read_text().splitlines()
  assert 'SHOP_BROWSE_DONE' in lines and not [l for l in lines if l.startswith(('ERROR:','SCRIPT ERROR:')) and l!='ERROR: Parameter "synth" is null.']
  visits=[json.loads(l[12:]) for l in lines if l.startswith('ELIGIBILITY ')]
  assert len(visits)==2
  for family,(ids,elapsed,results) in zip(['fixed','registry_and_unknown'],visits):
   assert len(results)==2*len(ids)
   if family not in ref:ref[family]=[ids,results]
   assert ref[family]==[ids,results]
   n=len(results)*32;val=elapsed/n;samples[i,v,family]=val;rows.append([i,v,family,n,elapsed,round(val,4)])
for family in ref:
 a,b=[[samples[i,v,family] for i in range(1,7)] for v in ['base','guard']]
 sums.append([family,round(median(a),4),round(median(b),4),round(median(a)/median(b),3),sum(x>y for x,y in zip(a,b))])
for name,data,cols in [('eligibility-samples',rows,'pair variant family calls elapsed_us us_per_call'),('eligibility-summary',sums,'family base_us candidate_us ratio faster_pairs')]:
 with (p/(name+'.csv')).open('w',newline='') as f:
  w=csv.writer(f);w.writerow(cols.split());w.writerows(data)
