from pathlib import Path
import csv,hashlib,json,re,zipfile
from PIL import Image
p=Path(__file__).resolve().parent
all_imgs={};results=[]
for v in ['base','reuse','guard']:
 for suffix in ['','-creator']:
  text=(p/f'checks/{v}{suffix}.log').read_text()
  assert 'All tests passed' in text and not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in text.splitlines()),(v,suffix)
  results.append([v,suffix or 'suite',re.search(r'Passing Tests\s+(\d+)',text)[1],re.search(r'Asserts\s+(\d+)',text)[1]])
 imgs={}
 for f in (p/f'checks/{v}-images').glob('*.png'):
  with Image.open(f) as im:imgs[f.name]=hashlib.sha256(im.convert('RGBA').tobytes()).hexdigest()
 assert len(imgs)==9 and (v=='base' or imgs==all_imgs['base'])
 all_imgs[v]=imgs
for lang in ['en','dual']:
 all_states=[]
 for v in ['base','reuse','guard']:
  lines=(p/f'restore-check/{v}-{lang}.log').read_text().splitlines()
  assert 'Verified original manual slot bytes' in lines and not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines)
  loads=[l for l in lines if l.startswith('LOADED ')];draws=[json.loads(l[7:]) for l in lines if l.startswith('DRAWER ')]
  assert len(loads)==1 and len(draws)==4
  all_states.append([loads,[[r[k] for k in ['line','focus','labels','pixels']] for r in draws]])
 assert all_states[0]==all_states[1]==all_states[2]
def write(name,cols,rows):
 with (p/name).open('w',newline='') as f:
  w=csv.writer(f);w.writerow(cols.split());w.writerows(rows)
write('tests.csv','variant suite tests assertions',results)
write('render-hashes.csv','variant file rgba_sha256',[[v,n,d] for v,imgs in all_imgs.items() for n,d in sorted(imgs.items())])
receipts=[]
for root,vs in [(p,{'base','reuse'}),(p/'overrides',{'base','reuse','guard'})]:
 d=root/'windows';run=json.loads((d/'run.json').read_text());assert run['conclusion']=='success' and run['headSha']==(d/'head.sha').read_text().strip()
 receipt_file=d/'packages.txt'
 if (d/'job.zip').exists():
  with zipfile.ZipFile(d/'job.zip') as z:
   member,=[x for x in z.namelist() if 'Compare dialogue parser' in x]
   receipt_file.write_text(''.join(line[line.index('PACK_FILE '):]+'\n' for line in z.read(member).decode('utf-8-sig').splitlines() if re.search(r'PACK_FILE \w+ DWM\.',line)))
 rec=re.findall(r'PACK_FILE (\w+) (DWM\.(?:exe|pck)) (\d+) (\w{64})',receipt_file.read_text())
 assert len(rec)==len(vs)*2 and {k for k,_,_,_ in rec}==vs and len({h for _,n,_,h in rec if n.endswith('exe')})==1 and len({h for _,n,_,h in rec if n.endswith('pck')})==len(vs)
 receipts.extend(['three' if root!=p else 'pair',*r] for r in rec)
write('release-receipts.csv','cohort variant file bytes sha256',receipts)
