from pathlib import Path
from statistics import median
from collections import defaultdict
import csv,json,sys
p=Path(__file__).resolve().parent
def surface(s):return [x for x in s if x.startswith(('APP ','LAUNCHER ','OUTCOME '))]
ref=surface((p/'reference.log').read_text().splitlines());assert len(ref)==5
tabs=[['artwork','Artwork','picture1'],['dialogue','Dialogue','TitleReturn'],['records','Records','TitleReturn']]
expected=[tabs[i] for i in [0,1,2,1,0,2]]
groups=defaultdict(dict);samples=[]
for cohort,root in [('first',p),('mount',p/'mount')]:
 for h in sys.argv[1:] or ['linux','windows']:
  for schedule in (['base','cold'] if cohort=='first' else ['base']):
   for i in range(1,5 if cohort=='first' else 7):
    for v in ([schedule,schedule+'lazy'] if cohort=='first' else ['base','baselazy','mount']):
     log=((root if h=='linux' else root/h)/f'{v}-{i}.log').read_text().splitlines()
     assert surface(log)==ref and 'RUNTIME_AT_CLICK false' in log
     errors=[x for x in log if x.startswith(('SCRIPT ERROR:','ERROR:'))]
     assert errors==(['ERROR: Parameter "synth" is null.'] if h=='linux' else []),errors
     def many(k):return [json.loads(x[len(k)+1:]) for x in log if x.startswith(k+' ')]
     def one(k):v,=many(k);return v
     t,g,total,focus,label=one('GALLERY_RETURN')
     assert focus=='TitleReturn' and t+g==total
     steps=many('GALLERY_TAB');assert [s[:3] for s in steps]==expected
     metrics={'new_account_to_caption':one('OPEN_US'),'new_account_to_desktop':one('THROUGH_DESKTOP_US'),'return_to_title':t,'gallery_open':g,'return_through_gallery':total,'six_tab_visits':one('TABS_TOTAL'),'return_through_six_tabs':one('RETURN_THROUGH_TABS')}
     assert one('GALLERY_READY')==(schedule=='base')
     for j,(tab,_,_,u) in enumerate(steps):
      metrics[tab+('_first' if j<3 else '_repeat')]=u
     for k,dispatch,draw in many('TIMING'):metrics[k]=draw
     for k,u in metrics.items():
      samples.append([cohort,h,schedule,i,v,k,u/1000]);groups[cohort,h,schedule,k][v,i]=u/1000
def write(n,cols,rows):
 with (p/n).open('w',newline='') as f:
  w=csv.writer(f);w.writerow(cols.split());w.writerows(rows)
write('samples.csv','cohort host schedule block variant action elapsed_ms',samples)
rows=[]
for (cohort,h,s,k),vals in groups.items():
 n=4 if cohort=='first' else 6
 def durations(v):return [vals[v,i] for i in range(1,n+1)]
 for v in ([s+'lazy'] if cohort=='first' else ['baselazy','mount']):
  a=durations(s);b=durations(v);diff=[y-x for x,y in zip(a,b)]
  rows.append([cohort,h,s,v,k,*[round(median(z),3) for z in (a,b,diff)],sum(x<0 for x in diff),n])
write('summary.csv','cohort host schedule candidate action baseline_ms candidate_ms paired_change_ms faster_blocks blocks',rows)
