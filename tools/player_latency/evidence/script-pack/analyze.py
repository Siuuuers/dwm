import csv,json,sys,re
from collections import defaultdict
from statistics import median
from pathlib import Path
p=Path(__file__).resolve().parent
orders=[['contacts','shop','minesweeper'],['shop','minesweeper','contacts'],['minesweeper','contacts','shop'],['minesweeper','shop','contacts'],['shop','contacts','minesweeper'],['contacts','minesweeper','shop']]
assert len({tuple(o) for o in orders})==6 and all(len(set(o))==3 for o in orders)
rows=[];summary=[];pairs=[];checks=[]
def records(log,key):return [json.loads(l[len(key)+1:]) for l in log if l.startswith(key+' ')]
def load(f,i):
 lines=f.read_text().splitlines()
 assert 'ROUTE_DONE' in lines and 'ORDER '+str(i) in lines and not [l for l in lines if l.startswith(('SCRIPT ERROR:','ERROR:'))],f
 order=orders[i]
 apps=records(lines,'APP');controls=records(lines,'CONTROLS');launcher,=records(lines,'LAUNCHER');outcome,=records(lines,'OUTCOME')
 assert [v[0] for v in apps]==[v[0] for v in controls]==order
 assert outcome==['line.Day1.one','line.Day1.one','a36a4358c44971b184ea5670c4470890a5bd45d228c1232287219aa1d9a8086e',True,'CheckComputer']
 assert len(launcher[0])==6
 assert all(x[1] and x[2]=='Home' and x[3] for x in apps)
 assert all(len(btns)>0 for _,btns in controls)
 for item in apps:
  if item[0]=='contacts' and re.fullmatch(r'@Button@\d+',item[3]):item[3]='generated Button'
 t=records(lines,'TIMING');assert [a[0] for a in t]==['open']+[k for a in order for k in (a,'home_'+a)]+['close','reopen','close_again']
 assert all(draw>=dispatch>=0 for _,dispatch,draw in t)
 focus=records(lines,'FOCUS');assert [v[0] for v in focus]==order
 ready,=[int(l[9:])/1000 for l in lines if l.startswith('READY_US ')]
 rt,=[x for x in lines if x.startswith('RUNTIME_AT_CLICK ')];warm,=records(lines,'WARM')
 return {k:[d/1000,f/1000] for k,d,f in t},[launcher,apps,controls,outcome,focus],ready,int(next(l[8:] for l in lines if l.startswith('OPEN_US ')))/1000,rt.split()[-1],warm
for host in sys.argv[1:] or ['windows']:
 d=p if host=='linux' else p/'windows'; groups=defaultdict(list)
 for i,order in enumerate(orders):
  for r in [1,2]:
   data={};states=[]
   for v in ['base','three']:
    t,state,ready,opening,runtime,warm=load(d/f'{v}-{i}-{r}.log',i);states.append(state)
    checks.append([host,i,r,v,runtime,sum(warm.values()),len(state[0][0]),*[len(a[1]) for a in state[2]]])
    data[v]={('all','new_account'):opening,('all','desktop'):t['open'][1],('all','close'):t['close'][1],('all','home_sum'):sum(t['home_'+app][1] for app in order),('all','app_draw_sum'):sum(t[app][1] for app in order),('all','app_dispatch_sum'):sum(t[app][0] for app in order)}
    data[v]['all','engine_to_title']=ready
    data[v]['all','account_through_close_sum']=opening+t['open'][1]+t['close'][1]+data[v]['all','home_sum']+data[v]['all','app_draw_sum']
    for pos,app in enumerate(order):
     data[v]['all',app]=t[app][1]
     data[v][app,'first' if pos==0 else 'later']=t[app][1]
     data[v][order[0]+' first','app_draw_sum']=data[v]['all','app_draw_sum']
     rows.append([host,i,r,v,pos+1,app,*t[app],*t['home_'+app]])
   assert states[0]==states[1],(host,i,r,'player state')
   for key,a in data['base'].items():
    b=data['three'][key];groups[key].append((a,b))
    pairs.append([host,i,r,*key,round(a,3),round(b,3),round(b-a,3)])
 for (scope,metric),values in groups.items():
  a,b=zip(*values);delta=[y-x for x,y in values]
  summary.append([host,scope,metric,len(a),round(median(a),3),round(median(b),3),round(median(a)/median(b),3),round(median(delta),3),sum(x<0 for x in delta)])
def write(name,cols,rows):
 with (p/name).open('w',newline='') as f:
  w=csv.writer(f);w.writerow(cols.split());w.writerows(rows)
write('samples.csv','host order repeat variant position app dispatch_ms draw_ms home_dispatch_ms home_draw_ms',rows)
write('paired.csv','host order repeat scope metric baseline_ms candidate_ms difference_ms',pairs)
write('summary.csv','host scope metric pairs baseline_ms candidate_ms ratio paired_change_ms faster_pairs',summary)
write('checks.csv','host order repeat variant runtime_ready resources_ready launcher_buttons app1_buttons app2_buttons app3_buttons',checks)
