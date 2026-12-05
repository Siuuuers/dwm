from pathlib import Path
import json,statistics as st
p=Path(__file__).resolve().parent
def samples(folder,pattern,n,spans):
 runs=[]
 for file in sorted(folder.glob(pattern)):
  lines=file.read_text().splitlines()
  assert 'ROUTE_DONE' in lines and any(l.startswith('RESTORE ["line.Day7.untouched.impulse.004"') for l in lines)
  if folder.name!='windows':assert 'Verified original manual slot bytes' in lines
  events,=[json.loads(l[9:]) for l in lines if l.startswith('TIMELINE ')]
  runs.append({k:t for k,t,_ in events})
 assert len(runs)==n
 for a,b in spans:
  values=[(r[b]-r[a])/1000 for r in runs];assert min(values)>=0
  print(folder.parent.name,folder.name,a,b,len(runs),round(st.median(values),3))
spans=[('style.begin','style.end'),('frontier.begin','frontier.end'),('frontier.end','publish.narrative'),('audio.begin','audio.end'),('art.begin','reading.begin'),('reading.begin','reading.end')]
samples(p/'detail','trace-*.log',6,spans)
samples(p/'nodes','trace-*.log',6,[('base.layout.begin','base.layout.created'),('layer.13.begin','layer.13.created'),('texture.picture1.begin','texture.picture1.ready'),('texture.picture3.begin','texture.picture3.ready')])
samples(p/'detail/windows','three-*.log',12,spans)
