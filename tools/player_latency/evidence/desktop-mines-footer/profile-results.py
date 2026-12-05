from pathlib import Path
from statistics import median
import csv,json,re
p=Path(__file__).resolve().parent
def parsed(lines,tag):return [json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
samples=[];check=[];methods=set()
import sys
hosts=sys.argv[1:] or ['linux','windows']
for host in hosts:
 for i in range(6):
  pair=[]
  for v in ['base','three']:
   long=((p/'phases'/f'{v}-{i}.log' if host=='linux' else p/'verified-phase/windows'/f'{v}-{i}-1.log')).read_text().splitlines()
   assert 'ROUTE_DONE' in long and not any(l.startswith(('SCRIPT ERROR:','ERROR:')) for l in long)
   tr,=parsed(long,'TRACE');state,=parsed(long,'BOARD');timing,=[r for r in parsed(long,'TIMING') if r[0]=='minesweeper']
   original=((p if host=='linux' else p/'windows')/f'{v}-{i}-1.log').read_text().splitlines()
   for tag in ['OUTCOME','APP','LAUNCHER','CONTROLS']:assert parsed(long,tag)==parsed(original,tag)
   hashes,footer,view=state;assert len(hashes)==2 and all(len(h)==64 for _,h in hashes) and footer and view['board']
   focus=parsed(long,"FOCUS");assert len(focus)==3
   pair.append([state,focus])
   methods.update(tr)
   for method,(n,us) in tr.items():samples.append([host,v,i,method,n,us/1000])
   check.append([host,v,i,len(footer),*[h for box,h in hashes]])
  assert pair[0]==pair[1],('rendered/public state mismatch',i)
def write(f,cols,rows):
 with (p/f).open('w',newline='') as w:
  wr=csv.writer(w);wr.writerow(cols.split());wr.writerows(rows)
write('phase-samples.csv','host variant order method calls inclusive_ms',samples)
write('phase-summary.csv','host method base_calls candidate_calls base_ms candidate_ms',[[h,m,*[median([s[k] for s in samples if s[0]==h and s[1]==v and s[3]==m]) for k in [4,5] for v in ['base','three']]] for h in hosts for m in sorted(methods)])
write('rendered.csv','host variant order footer_buttons body_rgba_sha256 footer_rgba_sha256',check)
for v in ['base','three']:
 t=(p/'checks'/f'{v}.log').read_text();assert 'All tests passed' in t and not re.search(r'^(?:SCRIPT ERROR:|ERROR:)',t,re.M)
