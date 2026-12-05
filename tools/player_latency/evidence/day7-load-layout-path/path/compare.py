from pathlib import Path
import json,statistics as st
p=Path(__file__).resolve().parent
def run(folder,n,attribution=False):
 results={}
 for v in ['base','three']:
  for file in folder.glob(v+'-*.log'):
   trial=file.stem.split('-',1)[1];lines=file.read_text().splitlines()
   if 'ROUTE_DONE' not in lines:continue
   if folder.name!='windows': assert 'Verified original manual slot bytes' in lines
   assert any(l.startswith('RESTORE ["line.Day7.untouched.impulse.004"') for l in lines)
   row,=[json.loads(l[9:]) for l in lines if l.startswith('TIMELINE ')]
   t={mark:ts for mark,ts,_ in row}
   intervals={'Load to drawn caption':('load.click','caption.drawn')}
   if attribution: intervals.update({'Resolve base layout information':('base.layout.begin','base.path.resolved'),'Load and instantiate resolved scene':('base.path.resolved','base.layout.created')})
   for name,(a,b) in intervals.items():results.setdefault(name,{}).setdefault(trial,{})[v]=(t[b]-t[a])/1000
 for name,r in results.items():
  pairs=[(pair['base'],pair['three']) for pair in r.values() if len(pair)==2]
  if not pairs:continue
  med=st.median
  print(folder.name,name,len(pairs),'base ms',round(med(x for x,y in pairs),3),'candidate ms',round(med(y for x,y in pairs),3),'paired ratio',round(med(x/y for x,y in pairs),3),'faster',sum(x>y for x,y in pairs))
  if __import__('sys').argv[1:]:assert len(pairs)==n
 if __import__('sys').argv[1:]:assert results
for name,n in [('linux',8),('windows',12),('attribution',5)]:run(p/name,n,name=='attribution')
