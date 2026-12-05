from pathlib import Path
import json,csv,hashlib,re,zipfile
from PIL import Image
p=Path(__file__).resolve().parent
variants=['base','baselazy','coldlazy','mount'];result=[]
for v in variants:
 for tail in ['','-creator']:
  log=(p/f'checks/{v}{tail}.log').read_text()
  assert not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in log.splitlines())
  assert 'All tests passed' in log
  assert 'DIALOGUE_LIBRARY_RENDER_COMPLETED' in log or tail=='-creator'
 pngs=sorted((p/f'checks/{v}-images').glob('*.png'))
 assert len(pngs)==9
 for f in pngs:
  with Image.open(f) as im:
   h=hashlib.sha256(im.convert('RGBA').tobytes()).hexdigest()
   result.append([v,f.name,*im.size,h])
for _,name,w,h,digest in result[:9]:
 assert all(r[2:]==[w,h,digest] for r in result if r[1]==name)
with (p/'pixel-hashes.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow(['revision','capture','width','height','rgba_sha256']);w.writerows(result)
for lang in ['en','dual']:
 records=[]
 for v in variants:
  log=(p/f'restore-check/{v}-{lang}.log').read_text().splitlines()
  assert 'Verified original manual slot bytes' in log and not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in log)
  line,=[json.loads(l[7:]) for l in log if l.startswith('LOADED ')]
  draws=[json.loads(l[7:]) for l in log if l.startswith('DRAWER ')];assert len(draws)==4
  records.append([line,[[d[k] for k in ['line','focus','labels','pixels']] for d in draws]])
 assert all(x==records[0] for x in records)
receipts=[]
for pre,vs in [('',{'base','baselazy','cold','coldlazy'}),('mount/',{'base','baselazy','mount'})]:
 d=p/(pre+'windows');run=json.loads((d/'run.json').read_text())
 assert run['conclusion']=='success' and run['headSha']==(d/'head.sha').read_text().strip()
 with zipfile.ZipFile(d/'job.zip') as z:
  member,=[x for x in z.namelist() if 'Compare dialogue parser' in x]
  rows=re.findall(r'PACK_FILE (\w+) (DWM\.(?:exe|pck)) (\d+) (\w{64})',z.read(member).decode('utf-8-sig'))
  assert len(rows)==2*len(vs) and {v for v,_,_,_ in rows}==vs
  assert len({h for _,f,_,h in rows if f.endswith('exe')})==1 and len({h for _,f,_,h in rows if f.endswith('pck')})==len(vs)
  receipts.extend([pre or 'first',*r] for r in rows)
with (p/'package-hashes.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow(['cohort','variant','file','bytes','sha256']);w.writerows(receipts)
