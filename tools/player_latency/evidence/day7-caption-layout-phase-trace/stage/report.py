from pathlib import Path
import sys
p=Path(__file__).resolve().parent
sys.path.insert(0,str(p.parent))
from report import read,group_report
records=[];table={}
a='stage_scene_reading_restore.';b='prepare_scene_reading_candidate.'
spans=[('Load dispatch','load.click','load.dispatched'),('Staging',a+'expand',a+'finish'),('Expand checkpoint',a+'expand',a+'expanded'),('Freeze checkpoint',a+'freeze',a+'candidate'),('Prepare candidate',a+'candidate',a+'checked'),('Resolve catalogue',b+'catalogue',b+'session'),('Configure and restore session if needed',b+'session',b+'frame')]
for v in ['base','three']:
 table[v]={}
 for k,dt,rows,lines in read(p,v,4,records):
  assert 'Verified original manual slot bytes' in lines
  timeline,=rows('TIMELINE');t={name:when for name,when,_ in timeline}
  table[v][k]={name:t[end]-t[start] for name,start,end in spans}
group_report('linux combined drafts with and without read-ahead',table,[row[0] for row in spans])
