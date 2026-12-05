from pathlib import Path
import json,re,zipfile
p=Path(__file__).resolve().parent/'windows'
r=json.loads((p/'run.json').read_text())
assert r['headSha']==(p/'head.sha').read_text().strip() and r['conclusion']=='success'
if (p/'job.zip').exists():
 with zipfile.ZipFile(p/'job.zip') as z:
  member,=[n for n in z.namelist() if 'Compare Day 7 restores' in n]
  packages=re.findall(r'PACK_FILE (\w+) (DWM\.(?:exe|pck)) (\d+) (\w{64})',z.read(member).decode('utf-8-sig'))
  (p/'packages.txt').write_text(''.join(' '.join(row)+'\n' for row in packages))
packages=[row.split() for row in (p/'packages.txt').read_text().splitlines()]
assert len(packages)==2 and {v for v,*_ in packages}=={'base'}
assert {name for _,name,_,_ in packages}=={'DWM.exe','DWM.pck'}
assert all(int(size)>0 and len(digest)==64 for _,_,size,digest in packages)
