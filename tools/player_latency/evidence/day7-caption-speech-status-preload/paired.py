import json, statistics, pathlib
p=pathlib.Path(__file__).resolve().parent
for host,n in [('windows',12),('linux',8)]:
 pairs=[]
 for group in (p,p/'repeat'):
  for f in sorted((group/host).glob('base-*.log')):
   alt=f.with_name(f.name.replace('base-','three-',1))
   def read(path):
    row,=[json.loads(l[8:]) for l in path.read_text().splitlines() if l.startswith('JOURNEY ')]
    return (row[3]-row[2],row[3])
   x,y=read(f),read(alt)
   pairs.append(((x[0]-y[0])/1000,x[0]/y[0],(x[1]-y[1])/1000))
 assert len(pairs)==2*n
 print(host,len(pairs),'pairs. Load median paired difference ms',round(statistics.median(v[0] for v in pairs),3),'ratio',round(statistics.median(v[1] for v in pairs),3),'faster in',sum(v[0]>0 for v in pairs),'startup through caption median paired difference ms',round(statistics.median(v[2] for v in pairs),3))
