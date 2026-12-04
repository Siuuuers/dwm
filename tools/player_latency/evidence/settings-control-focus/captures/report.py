from PIL import Image, ImageChops
from itertools import combinations
from pathlib import Path
import json, csv, hashlib
root=Path(__file__).resolve().parent
results=[]
for mode in ('dual','large'):
    for step in (0,2,4,8,10,12):
        for entering in ([1] if step in (2,10) else [0,1]):
            imgs={}
            for v in ('base','trial'):
                for n in (1,2):
                    spec=f'{v}-{n}'
                    log=(root/mode/(spec+'.log')).read_text()
                    moves=[json.loads(s.partition(' ')[2]) for s in log.splitlines() if s.startswith('FOCUS_MOVE ')]
                    assert 'Verified original manual slot bytes' in log and len(moves)==26
                    r,=[r for r in moves if r[0]==step and r[2]==bool(entering)]
                    f=root/mode/f'{spec}-{step}-{entering}.png'
                    img=Image.open(f).convert('RGBA')
                    assert hashlib.sha256(img.tobytes()).hexdigest()==r[-1]
                    imgs[spec]=img
            for a,b in combinations(imgs,2):
                diff=ImageChops.difference(imgs[a],imgs[b])
                count=sum(n for n,color in diff.getcolors(diff.width*diff.height) if any(color))
                results.append((mode,step,entering,a,b,count))
with (root/'differences.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['profile','step','entered','a','b','changed_pixels']);w.writerows(results)
for mode in ('dual','large'):
    rr=[r for r in results if r[0]==mode]
    for label,pairs in [('baseline',[r for r in rr if r[3].startswith('base') and r[4].startswith('base')]),('between revisions',[r for r in rr if r[3].startswith('base') and r[4].startswith('trial')])]:
        print(mode,label,'maximum changed pixels per captured panel',max(r[5] for r in pairs))
