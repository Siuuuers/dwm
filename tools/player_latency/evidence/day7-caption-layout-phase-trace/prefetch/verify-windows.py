from pathlib import Path
import json,re,zipfile
p=Path(__file__).resolve().parent/'windows'
r=json.loads((p/'run.json').read_text());assert r['conclusion']=='success' and r['headSha']==(p/'head.sha').read_text().strip()
if (p/'job.zip').exists():
 with zipfile.ZipFile(p/'job.zip') as z:
  member,=[n for n in z.namelist() if 'Compare Shop browsing' in n]
  rows=re.findall(r'PACK_FILE (\w+) (DWM\.(?:exe|pck)) (\d+) (\w{64})',z.read(member).decode('utf-8-sig'))
  (p/'packages.txt').write_text(''.join(' '.join(row)+'\n' for row in rows))
packages=[line.split() for line in (p/'packages.txt').read_text().splitlines()]
assert len(packages)==2 and {v for v,*_ in packages}=={'three'} and {n for v,n,*_ in packages}=={'DWM.exe','DWM.pck'}
