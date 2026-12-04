from pathlib import Path
import re,json,csv
from statistics import median
root=Path(__file__).resolve().parent
samples=[];expected={}
for group,required in [('final',12),('windows',12)]:
 files=list((root/group).glob('[1-9]*-*.log'))
 assert len(files)==required,(group,len(files))
 for f in files:
  trial,rev=f.stem.split('-')
  rows=re.findall(r'BOARD_TIME (\w+) (\d+) (\d+) (.+)',f.read_text());assert len(rows)==9,f
  for difficulty,seed,elapsed,raw in rows:
   result=json.loads(raw);assert result['ok'] and result['value']['case_id']==f'search:{difficulty}:default:{int(seed):03d}'
   assert expected.setdefault((difficulty,seed),result)==result
   samples.append((group,int(trial),rev,difficulty,int(seed),int(elapsed)/1000,result['value']['search_operations'],result['value']['slices']))
with (root/'samples.csv').open('w') as f:
 w=csv.writer(f);w.writerow(['series','trial','revision','difficulty','seed','ms','logical_operations','slices']);w.writerows(sorted(samples))
with (root/'medians.csv').open('w') as f:
 w=csv.writer(f);w.writerow(['platform','difficulty','base_ms','parent_ms','draft_ms','base_over_draft','parent_over_draft'])
 for group,platform in [('final','Linux'),('windows','Windows')]:
  for difficulty in ['beginner','intermediate','expert']:
   vals=[]
   for rev in ['base','parent','draft']:
    process={}
    for g,t,r,d,seed,ms,*_ in samples:
     if (g,r,d)==(group,rev,difficulty):process.setdefault(t,[]).append(ms)
    assert len(process)==4 and all(len(v)==3 for v in process.values())
    vals.append(median(sum(v) for v in process.values()))
   w.writerow([platform,difficulty,*[round(v,3) for v in vals],round(vals[0]/vals[2],3),round(vals[1]/vals[2],3)])
public=[]
identities={}
for f in (root/'public').glob('[1-9]*-*.log'):
 trial,rev=f.stem.split('-')
 rows=re.findall(r'PUBLIC_TIME (\w+) (\w+) (\d+) (\d+) ([a-f0-9]{64})',f.read_text())
 assert len(rows)==6,f
 for difficulty,mode,elapsed,slices,digest in rows:
  assert identities.setdefault((difficulty,mode),(slices,digest))==(slices,digest)
  public.append((int(trial),rev,difficulty,mode,int(elapsed)/1000,int(slices),digest))
assert len(public)==72
with (root/'public-samples.csv').open('w') as f:
 w=csv.writer(f);w.writerow(['trial','revision','difficulty','mode','ms','slices','complete_result_sha256']);w.writerows(sorted(public))
with (root/'public-medians.csv').open('w') as f:
 w=csv.writer(f);w.writerow(['difficulty','mode','base_ms','parent_ms','draft_ms','base_over_draft','parent_over_draft'])
 for difficulty in ['beginner','intermediate','expert']:
  for mode in ['ordinary','debug']:
   vals=[]
   for rev in ['base','parent','draft']:
    points=[e for t,r,d,m,e,*_ in public if (r,d,m)==(rev,difficulty,mode)]
    assert len(points)==4
    vals.append(median(points))
   w.writerow([difficulty,mode,*[round(v,3) for v in vals],round(vals[0]/vals[2],3),round(vals[1]/vals[2],3)])
