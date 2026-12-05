from collections import Counter
from pathlib import Path
import json,re,statistics as st
root=Path(__file__).resolve().parent
def read(folder,v,n,records):
 files=sorted(folder.glob(v+'-*.log'));assert len(files)==n
 for f in files:
  lines=f.read_text().splitlines();assert 'ROUTE_DONE' in lines and not any(l.startswith('SCRIPT ERROR') for l in lines),f
  if folder.name=='linux':assert 'Verified original manual slot bytes' in lines
  def rows(key):
   return [json.loads(l[len(key)+1:]) for l in lines if l.startswith(key+' ')]
  restore,=rows('RESTORE');assert restore[0]=='line.Day7.untouched.impulse.004'
  layout,=rows('LAYOUT');assert len(layout[2])==3 and layout[3]==restore[0]
  speech,=rows('SPEECH_STATUS');assert speech[0]==speech[2]=='Read Aloud encountered a problem.'
  records.append((layout,speech))
  yield f.stem.split('-',1)[1],restore[1],rows,lines
def group_report(host,table,metrics):
 a,b=table['base'],table['three'];assert a.keys()==b.keys()
 for key in metrics:
  pairs=[(a[k][key],b[k][key]) for k in a];x,y=zip(*pairs)
  med=st.median
  print(host,key,'n',len(x),'baseline and candidate ms',round(med(x)/1000,3),round(med(y)/1000,3),'paired saving ms',round(med(u-v for u,v in pairs)/1000,3),'candidate faster',sum(u>v for u,v in pairs))
def analyze():
 records=[]
 for os,n in [('linux',6),('windows',12)]:
  t={}
  for v in ('base','three'):
   t[v]={}
   for k,duration,rows,_ in read(root/os,v,n,records):
    spans,=rows('SPANS');cost=Counter();counts=Counter()
    for name,start,end in spans:
     assert 0<=start<=end<=duration+2000
     cost[name]+=end-start;counts[name]+=1
    for name in ['style.create_layout','style._attach_layout','art.refresh_art','caption._ready','caption._layout_stack','caption._measure_leaves','rail._apply_projection']:
     assert counts[name]>0,(k,name)
    timeline,=rows('TIMELINE')
    ticks={name:t for name,t,_ in timeline}
    cost['Click input dispatch']=ticks['load.dispatched']-ticks['load.click']
    cost['Admission to drawn frame']=ticks['caption.drawn']-ticks['caption.admitted']
    cost['Load to drawn caption']=duration
    t[v][k]=cost
  group_report(os,t,['Load to drawn caption','Click input dispatch','Admission to drawn frame','style.create_layout','style._attach_layout','art.refresh_art','caption._ready','caption._layout_stack','caption._measure_leaves','rail._apply_projection'])
 assert all(r==records[0] for r in records)
if __name__=='__main__':analyze()
