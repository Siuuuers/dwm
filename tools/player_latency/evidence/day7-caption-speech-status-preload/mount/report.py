import json,statistics
from pathlib import Path
p=Path(__file__).resolve().parent
for name,a,b in [('Speech label construction','caption.speech','caption.bind'),('Caption ready','caption.ready','caption.ready.end'),('Load action','load.click','caption.drawn')]:
 samples={'base':[],'three':[]}
 for v,times in samples.items():
  for i in range(1,6):
   lines=(p/f'{v}-{i}.log').read_text().splitlines();assert lines[-1]=='Verified original manual slot bytes' and 'ROUTE_DONE' in lines
   row,=[json.loads(s[9:]) for s in lines if s.startswith('TIMELINE ')]
   t={k:ts for k,ts,_ in row};times.append((t[b]-t[a])/1000)
 x,y=samples.values()
 print(name, 'median ms', round(statistics.median(x),3),round(statistics.median(y),3),'faster pairs',sum(a>b for a,b in zip(x,y)),'of',len(x))
