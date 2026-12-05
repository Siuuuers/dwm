from pathlib import Path
from statistics import median
import json,csv,re
p=Path(__file__).resolve().parent
def write(name,cols,rows):
 with (p/name).open('w',newline='') as f:
  w=csv.writer(f);w.writerow(cols.split());w.writerows(rows)
reference={};samples=[];summary=[];checks=[]
for host,folder in [('linux',p/'comparison'),('windows',p/'windows')]:
 pairs={}
 for i in range(1,7):
  for v in ['base','guard']:
   log=(folder/f'{v}-{i}.log').read_text().splitlines()
   rows=[json.loads(l[7:]) for l in log if l.startswith('LOOKUP ')]
   assert len(rows)==2
   for (family,n),(keys,time,total,details) in zip([('fixed',6),('registry',3)],rows):
    assert n==len(keys)==len(details) and set(keys)==set(details)
    assert total==200*sum(details[k]['price'] for k in keys)
    assert all(details[k]['id']==k and details[k]['effect_ids'] for k in keys)
    if family not in reference:reference[family]=(keys,total,details)
    assert (keys,total,details)==reference[family]
    us=time/(200*n)
    pairs[i,v,family]=us
    samples.append([host,i,v,family,n*200,time,round(us,4)])
 for family in reference:
  a,b=[[pairs[i,v,family] for i in range(1,7)] for v in ['base','guard']]
  summary.append([host,family,round(median(a),4),round(median(b),4),round(median(a)/median(b),3),sum(y<x for x,y in zip(a,b))])
write('lookup-samples.csv','host pair variant family calls elapsed_us us_per_call',samples)
write('lookup-summary.csv','host family baseline_us candidate_us ratio faster_pairs',summary)
for v in ['base','guard']:
 s=(p/'comparison'/f'purchase-{v}.log').read_text()
 assert 'All tests passed' in s and not re.search(r'^(?:ERROR:|SCRIPT ERROR:)',s,re.M)
 assert 'test_shop_live_purchase_custody_duplicate_and_manual_save' in s
 checks.append([v,re.search(r'Passing Tests\s+(\d+)',s)[1],re.search(r'Asserts\s+(\d+)',s)[1]])
write('purchase-checks.csv','variant tests assertions',checks)
