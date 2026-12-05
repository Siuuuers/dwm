import json,statistics as st
from pathlib import Path
p=Path(__file__).resolve().parent
for host,n in [('linux',8),('windows',12)]:
 folder=p/host
 for mode,k in [('Day 7 Load',None),('dispatch',5),('first drawn frame',6)]:
  measurements={'base':{},'three':{}}
  for v,g in measurements.items():
   for f in sorted(folder.glob(v+'-*.log')):
    lines=f.read_text().splitlines()
    if 'ROUTE_DONE' not in lines:continue
    if host=='linux':assert 'Verified original manual slot bytes' in lines
    clicks=[json.loads(l[11:]) for l in lines if l.startswith('AUTO_CLICK ')]
    assert len(clicks)==8
    for i,row in enumerate(clicks):
     assert row[:4]==[i,i%2==0,i%2==0,'line.Day7.untouched.impulse.004']
     assert row[4]==('Auto · On' if i%2==0 else 'Auto · Off'),row
    journey,=[json.loads(l[8:]) for l in lines if l.startswith('JOURNEY ')]
    g[f.stem.split('-',1)[1]]=(journey[3]-journey[2])/1000 if k is None else st.median(row[k]/1000 for row in clicks)
  x,y=measurements.values()
  if not x or not y:continue
  pairs=[(x[i],y[i]) for i in sorted(x.keys() & y.keys())]
  if not pairs:continue
  print(host,mode,'pairs',len(pairs),'median baseline and candidate ms',*[round(st.median(vals),3) for vals in zip(*pairs)],'median paired saving ms',round(st.median(a-b for a,b in pairs),3),'faster in',sum(a>b for a,b in pairs))
  if __import__('sys').argv[1:]:assert len(pairs)==n
