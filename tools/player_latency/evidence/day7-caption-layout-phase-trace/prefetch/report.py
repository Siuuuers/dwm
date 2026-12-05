from pathlib import Path
import sys, statistics as st
p=Path(__file__).resolve().parent
sys.path.insert(0,str(p.parent))
from report import read,group_report
records=[]
for host,n in [('linux',8),('windows',12)]:
 table={};visual_ref=None
 for version in ('base','three'):
  table[version]={};states=[];costs=[]
  for ident,load,rows,lines in read(p/host,version,n,records):
   (requests,status,drain),=rows('READ_AHEAD')
   if version=='three':
    assert len(requests)==len(status)==3 and all(x[2]==0 for x in requests)
    assert len(set(x[0] for x in requests))==3
    states.append(status);costs.append(sum(x[3] for x in requests))
   else:assert not requests and not status
   art,=rows('ART_SOURCE');assert art['presentation']['portraits']==['picture1'] and art['presentation']['background']=='picture3'
   pixels,=[l for l in lines if l.startswith('ART_PIXELS ')]
   visual=(pixels,art)
   if visual_ref is None:visual_ref=visual
   assert visual==visual_ref,(host,version,ident)
   j,=rows('JOURNEY')
   table[version][ident]={'Load to drawn caption':load,'Load including post-draw request collection':j[3]-j[2]+drain,'Request collection after draw':drain,'Engine start to drawn caption':j[3]}
  if states: print(host,'request submission median ms',round(st.median(costs)/1000,3),'states at draw',sorted(set(tuple(s) for s in states)))
 group_report(host,table,['Load to drawn caption','Load including post-draw request collection','Request collection after draw','Engine start to drawn caption'])
assert all(r==records[0] for r in records)
