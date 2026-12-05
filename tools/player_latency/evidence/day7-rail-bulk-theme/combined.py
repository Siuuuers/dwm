from pathlib import Path
from statistics import median
import json
p=Path(__file__).resolve().parent
for host,n in [('linux',8),('windows',12)]:
 pairs=[]
 for folder in [p/host,p/'auto'/host]:
  files=sorted(folder.glob('base-*.log'));assert len(files)==n
  for f in files:
   def timing(file):
    lines=file.read_text().splitlines();assert 'ROUTE_DONE' in lines
    j,=[json.loads(l[8:]) for l in lines if l.startswith('JOURNEY ')]
    return (j[3]-j[2])/1000,j[3]/1000
   pairs.append([timing(f),timing(f.with_name(f.name.replace('base-','three-')))])
 for i,label in enumerate(['Day 7 Load','Engine start through restored caption']):
  gains=[a[i]-b[i] for a,b in pairs];ratios=[a[i]/b[i] for a,b in pairs]
  print(host,label,len(pairs),'pairs, median saving ms',round(median(gains),3),'median ratio',round(median(ratios),3),'faster',sum(t>0 for t in gains))
