from pathlib import Path
from statistics import median
import json,sys
p=Path(__file__).resolve().parent
layout_ref=None
status_ref=None
rails={}
for folder,n in [('linux',8),('windows',12)]:
 trials={}
 for f in (p/folder).glob('*.log'):
  if not f.stem.startswith(('three-','base-')):continue
  lines=f.read_text().splitlines()
  if 'ROUTE_DONE' not in lines:continue
  if folder=='linux' and 'Verified original manual slot bytes' not in lines:continue
  layout,=[json.loads(l[7:]) for l in lines if l.startswith('LAYOUT ')]
  default='res://addons/dialogic/Modules/DefaultLayoutParts/Base_Default/default_layout_base.tscn'
  assert layout[0]==default and layout[1]==default and len(layout[2])==3 and layout[3]=='line.Day7.untouched.impulse.004',layout
  if layout_ref is None:layout_ref=layout
  assert layout==layout_ref,layout
  ready,title,click,caption,mem,=next(json.loads(l[8:]) for l in lines if l.startswith('JOURNEY '))
  assert ready<=title<=click<=caption
  rail,=[json.loads(l[5:]) for l in lines if l.startswith('RAIL ')]
  assert len(rail)==7
  if folder not in rails: rails[folder]=rail
  assert rail==rails[folder],(folder,f,rail)
  v,i=f.stem.split('-',1)
  status,=[json.loads(l[14:]) for l in lines if l.startswith('SPEECH_STATUS ')]
  if status_ref is None:status_ref=status
  assert status==status_ref
  trials.setdefault(i,{})[v]=[value/1000 for value in (ready,title,click,caption,caption-click)]+[mem/1048576]
 completed=[pair for pair in trials.values() if len(pair)==2]
 if len(sys.argv)>1:assert len(completed)==n
 for col,name in enumerate(['runtime ready ms','drawn ready title ms','Load click since engine start ms','drawn caption since engine start ms','Load to drawn caption ms','static engine memory at caption MiB']):
  if not completed:continue
  pairs=[(pair['base'][col],pair['three'][col]) for pair in completed]; a,b=zip(*pairs)
  print(folder,name,len(pairs),round(median(a),3),round(median(b),3),round(median(x-y for x,y in pairs),3),sum(x>y for x,y in pairs))
