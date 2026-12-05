from pathlib import Path
import csv,json,statistics as st
p=Path(__file__).resolve().parent
rows=[]
for host,folder,variant,n in [('Linux',p,'base',6),('Linux',p,'trace',6),('Windows',p/'windows','base',12),('Windows',p/'windows','three',12)]:
 files=sorted(folder.glob(variant+'-*.log'));assert len(files)==n
 for f in files:
  lines=f.read_text().splitlines();assert 'ROUTE_DONE' in lines
  if host=='Linux':assert 'Verified original manual slot bytes' in lines
  line,=[json.loads(s[8:])[0] for s in lines if s.startswith('RESTORE ')];assert line=='line.Day7.untouched.impulse.004'
  events,=[json.loads(s[9:]) for s in lines if s.startswith('TIMELINE ')]
  times={k:t for k,t,_ in events}
  intervals=[('Load to drawn caption','load.click','caption.drawn'),('Input dispatch','load.click','load.dispatched')]
  if variant!='base':intervals.extend([('Audio apply to route apply','apply.audio','apply.route'),('Narrative apply to journal install','apply.narrative','journal.install'),('Narrative activation to publication','activate.narrative','publish.narrative'),('Narrative publication to route publication','publish.narrative','publish.route'),('Restore signal to drawn caption','restore.emit','caption.drawn')])
  for name,a,b in intervals:
   dt=(times[b]-times[a])/1000;assert dt>=0
   rows.append([host,'trace' if variant!='base' else 'base',f.stem,name,dt])
with (p/'samples.csv').open('w') as f:
 w=csv.writer(f);w.writerow(['OS','mode','trial','interval','ms']);w.writerows(rows)
for host,mode,name in dict.fromkeys((h,m,k) for h,m,_,k,_ in rows):
 vals=[t for h,m,_,k,t in rows if (h,m,k)==(host,mode,name)]
 print(host,mode,name,len(vals),round(st.median(vals),2))
for name,a,b in [('Prepare witnessed style','style.begin','style.end'),('Apply arrival audio','audio.begin','audio.end'),('Restore reading frontier','frontier.begin','frontier.end'),('Validate publication','validate.begin','validate.end'),('Freeze restore state','freeze.begin','art.begin'),('Publish art signal','art.begin','reading.begin'),('Publish reading signal','reading.begin','reading.end')]:
 values=[]
 for i in range(1,7):
  lines=(p/'detail'/f'trace-{i}.log').read_text().splitlines()
  assert 'ROUTE_DONE' in lines and 'Verified original manual slot bytes' in lines
  assert any(s.startswith('RESTORE ["line.Day7.untouched.impulse.004"') for s in lines)
  events,=[json.loads(s[9:]) for s in lines if s.startswith('TIMELINE ')]
  times={k:t for k,t,_ in events};values.append((times[b]-times[a])/1000)
 print('Linux detailed',name,len(values),round(st.median(values),2))
