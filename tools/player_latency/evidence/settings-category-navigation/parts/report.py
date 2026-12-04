from pathlib import Path
from statistics import median
from itertools import combinations
from PIL import Image,ImageChops
import hashlib,json
root=Path(__file__).resolve().parent
for v in ('base','rail'):
    launches=[]
    for i in range(1,4):
        log=(root/f'{v}-{i}.log').read_text()
        assert 'Verified original manual slot bytes' in log
        inputs=[json.loads(s[9:]) for s in log.splitlines() if s.startswith('CATEGORY ')]
        spans=[json.loads(s[13:]) for s in log.splitlines() if s.startswith('SELECT_PARTS ')][-14:]
        assert len(inputs)==len(spans)==14 and [r[1] for r in inputs]==[r[0] for r in spans]
        launches.append([median(c) for c in zip(*(r[1:] for r in spans))])
    print(v,'median category-change stages in microseconds, depart, sheet visibility and rail styles, footer and redraw:',[round(median(c),1) for c in zip(*launches)])
for step in [0,2,4,8]:
    images={}
    for f in sorted(root.glob(f'*-*-{step}.png')):
        im=Image.open(f).convert('RGBA')
        images[hashlib.sha256(im.tobytes()).hexdigest()]=im
    distances=[]
    for a,b in combinations(images.values(),2):
        diff=ImageChops.difference(a,b).convert('RGB')
        distances.append(sum(n for n,rgb in diff.getcolors(diff.width*diff.height) if rgb!=(0,0,0)))
    print('dual profile step',step,'distinct images',len(images),'max different panel pixels',max(distances,default=0))
