import csv,json,statistics
from pathlib import Path
p=Path(__file__).resolve().parent
ref=[i for i in (p.parent/'reference.log').read_text().splitlines() if i.startswith(('LAUNCHER ','APP ','OUTCOME '))]
data=[]
for i in range(1,5):
 for v in ['revised','defer']:
  lines=(p/f'{v}-{i}.log').read_text().splitlines()
  assert [x for x in lines if x.startswith(('LAUNCHER ','APP ','OUTCOME '))]==ref
  assert [x for x in lines if x.startswith(('ERROR:','SCRIPT ERROR:'))]==['ERROR: Parameter "synth" is null.']
  def one(prefix):
   s,=[json.loads(x[len(prefix):]) for x in lines if x.startswith(prefix)]
   return s
  wait=one('READING_WAIT_US ');assert wait>900000
  _,dispatch,draw=next(d for x in lines if x.startswith('TIMING ') and (d:=json.loads(x[7:]))[0]=='shop')
  t,g,total,focus,name=one('GALLERY_RETURN ');assert t+g==total and focus=='TitleReturn'
  data.append([i,v,wait/1000,one('SHOP_LOADER ')[0],one('GALLERY_READY '),draw/1000,g/1000,total/1000])
with (p/'samples.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow(['block','variant','intentional_wait_ms','shop_active_request','gallery_ready','shop_ms','returned_gallery_ms','return_through_gallery_ms']);w.writerows(data)
with (p/'summary.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow(['metric','previous_ms','deferred_ms','paired_change_ms','faster_pairs'])
 for k,label in [(2,'intentional_wait'),(5,'shop'),(6,'returned_gallery'),(7,'return_through_gallery')]:
  a=[r[k] for r in data if r[1]=='revised'];b=[r[k] for r in data if r[1]=='defer'];d=[y-x for x,y in zip(a,b)]
  w.writerow([label,*[round(statistics.median(x),2) for x in (a,b,d)],sum(x<0 for x in d)])
