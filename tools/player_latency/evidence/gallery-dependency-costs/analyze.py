import csv,json,sys
from pathlib import Path
from collections import defaultdict
from statistics import median
p=Path(__file__).resolve().parent
reference=[l for l in (p/'reference.log').read_text().splitlines() if l.startswith(('LAUNCHER ','APP ','OUTCOME '))]
def write(name,columns,rows):
 with (p/name).open('w',newline='') as f:
  w=csv.writer(f);w.writerow(columns.split());w.writerows(rows)
file_samples=[];metrics=[];costs=defaultdict(list);paired=defaultdict(dict)
def trial(lines,host):
 assert [l for l in lines if l.startswith(('LAUNCHER ','APP ','OUTCOME '))]==reference and 'RUNTIME_AT_CLICK false' in lines
 errors=[l for l in lines if l.startswith(('ERROR:','SCRIPT ERROR:'))]
 assert errors==(['ERROR: Parameter "synth" is null.'] if host=='linux' else []),errors
 def records(prefix):return [json.loads(l[len(prefix):]) for l in lines if l.startswith(prefix)]
 def one(prefix):r,=records(prefix);return r
 title,gallery,both,focus,name=one('GALLERY_RETURN ');assert title+gallery==both and focus=='TitleReturn'
 tabs=records('GALLERY_TAB ')
 assert [s[:3] for s in tabs]==[['artwork','Artwork','picture1'],['dialogue','Dialogue','TitleReturn'],['records','Records','TitleReturn']],tabs
 values={'title_return':title,'gallery_open':gallery,'return_through_gallery':both,'new_account_caption':one('OPEN_US '),'new_account_desktop':one('THROUGH_DESKTOP_US '),'longest_frame':max(one('GAPS ')[1:-1])}
 for tab,_,_,t in tabs:values['tab_'+tab]=t
 for label,_,draw in records('TIMING '):values[label]=draw
 return one,values
for host in sys.argv[1:] or ['linux','windows']:
 root=p if host=='linux' else p/host
 for i in range(1,5):
  for mode in ['normal','direct','forward','reverse']:
   one,values=trial((root/f'{mode}-{i}.log').read_text().splitlines(),host)
   m,active,rows=one('GALLERY_COST ');assert m==mode and active==''
   assert len(rows)=={'normal':0,'direct':1,'forward':17,'reverse':17}[mode]
   if rows:assert rows[-1][0]=='res://scenes/menu/GalleryScene.tscn' and rows[-1][1]==False
   for j,(path,cached,us) in enumerate(rows,1):
    file_samples.append([host,i,m,j,path,cached,us/1000]); costs[host,m,path].append((cached,us/1000))
   total=sum(x[2] for x in rows)
   values.update(probe_load=total,load_plus_return=total+values['return_through_gallery'])
   metrics.extend([host,mode,i,k,v/1000] for k,v in values.items())
 root=p/'threaded' if host=='linux' else p/'threaded/windows'
 for i in range(1,5):
  for v in ['base','baseparallel','cold','coldparallel']:
   one,values=trial((root/f'{v}-{i}.log').read_text().splitlines(),host)
   active=one('SHOP_LOADER ');ready=one('GALLERY_READY ')
   for k,t in values.items():paired[host,k][v,i]=t/1000
   metrics.extend([host,v,i,k,t/1000] for k,t in values.items())
write('resource-samples.csv','host block mode ordinal path cached ms',file_samples)
write('resource-summary.csv','host mode path cached_count median_ms',[[*k,sum(x for x,_ in v),round(median(t for _,t in v),3)] for k,v in costs.items()])
write('timings.csv','host variant block metric ms',metrics)
groups=defaultdict(list)
for h,v,i,k,t in metrics:groups[h,v,k].append(t)
write('timing-medians.csv','host variant metric median_ms',[[*k,round(median(v),3)] for k,v in groups.items()])
out=[]
for (h,k),d in paired.items():
 for v in ['base','cold']:
  a=[d[v,i] for i in range(1,5)];b=[d[v+'parallel',i] for i in range(1,5)]
  diff=[y-x for x,y in zip(a,b)]
  out.append([h,v,k,*[round(median(x),3) for x in (a,b,diff)],sum(t<0 for t in diff)])
write('threaded-comparison.csv','host schedule metric serial_ms parallel_ms paired_change_ms faster_blocks',out)
