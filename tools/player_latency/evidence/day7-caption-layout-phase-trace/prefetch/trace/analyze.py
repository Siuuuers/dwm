from pathlib import Path
import sys
from collections import Counter
p=Path(__file__).resolve().parent
sys.path.insert(0,str(p.parent.parent))
from report import read,group_report
records=[];result={}
labels=['style.create_layout','style._attach_layout','art.refresh_art','caption._layout_stack','Load to drawn caption']
for v in ['base','three']:
 result[v]={}
 for k,dt,rows,_ in read(p,v,5,records):
  assert 'Verified original manual slot bytes' in _
  spans,=rows('SPANS');cost=Counter()
  for name,a,b in spans:cost[name]+=b-a
  cost['Load to drawn caption']=dt;assert all(cost[label]>0 for label in labels)
  result[v][k]=cost
group_report('linux traced read-ahead',result,labels)
