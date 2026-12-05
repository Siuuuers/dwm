import csv,json,sys,statistics,collections
from pathlib import Path
p=Path(__file__).resolve().parent
reference_path=p/'reference.log'
def surface(lines):
 return [x for x in lines if x.startswith(('LAUNCHER ','APP ','OUTCOME '))]
expected=surface(reference_path.read_text().splitlines())
assert len(expected)==5
def one(lines,prefix):
 data,=[json.loads(x[len(prefix):]) for x in lines if x.startswith(prefix)]
 return data
samples=[];states=[];buckets=collections.defaultdict(dict)
for host in sys.argv[1:] or ['linux','windows']:
 for i in range(1,7):
  for variant in ['base','revised','defer']:
   path=(p if host=='linux' else p/host)/f'{variant}-{i}.log';lines=path.read_text().splitlines()
   assert surface(lines)==expected and 'RUNTIME_AT_CLICK false' in lines, path
   errors=[x for x in lines if x.startswith(('SCRIPT ERROR:','ERROR:'))]
   assert not errors or (host=='linux' and errors==['ERROR: Parameter "synth" is null.']), (path,errors)
   t,g,total,focus,label=one(lines,'GALLERY_RETURN ')
   assert t+g==total and focus=='TitleReturn' and label=='',path
   active,pending,phase=one(lines,'SHOP_LOADER ');ready=one(lines,'GALLERY_READY ')
   states.append([host,i,variant,phase,active,json.dumps(pending),ready,focus,len(errors)])
   d={'new_account_caption':one(lines,'OPEN_US '),'new_account_desktop':one(lines,'THROUGH_DESKTOP_US '),'return_title':t,'returned_gallery':g,'return_through_gallery':total}
   a,exit_at,caption,phases=one(lines,'PHASES ')
   # Reconstruct the first complete frame covering departure from the title.
   now=a;gaps=one(lines,'GAPS ')
   assert sum(gaps)==caption-a
   d['longest_startup_frame']=max(gaps[1:-1])
   for x in lines:
    if x.startswith('TIMING '):
     name,dispatch,draw=json.loads(x[7:]);d[name+'_draw']=draw
     if name=='shop': d['shop_dispatch']=dispatch
   for k,v in d.items():
    n=v/1000;samples.append([host,i,variant,k,n]);buckets[host,k][variant,i]=n
def write(path,header,rows):
 with (p/path).open('w',newline='') as f:
  w=csv.writer(f);w.writerow(header.split());w.writerows(rows)
write('samples.csv','host block variant metric ms',samples)
write('loader-states.csv','host block variant phase active pending gallery_ready_at_return gallery_focus speech_errors',states)
out=[]
for (host,k),d in buckets.items():
 a,b,c=([d[v,i] for i in range(1,7)] for v in ['base','revised','defer'])
 change=lambda x,y:[j-i for i,j in zip(x,y)]
 da,db=change(a,c),change(b,c)
 out.append([host,k,*[round(statistics.median(x),2) for x in (a,b,c,da,db)],sum(x<0 for x in da),sum(x<0 for x in db)])
write('summary.csv','host metric baseline_ms revised_ms defer_ms paired_vs_baseline_ms paired_vs_revised_ms faster_than_baseline_blocks faster_than_revised_blocks',out)
