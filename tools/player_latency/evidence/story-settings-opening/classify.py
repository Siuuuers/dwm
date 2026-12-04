from pathlib import Path
from collections import Counter
from PIL import Image,ImageChops
import json
p=Path(__file__).resolve().parent
expected={r['screen'] for f in p.glob('base-1-*.log') for r in [json.loads(next(l[13:] for l in f.read_text().splitlines() if l.startswith('SETTING_OPEN ')))]}
files=[p/'mount'/f'{h}.png' for h in sorted(expected)]
if len(files)==2 and all(f.exists() for f in files):
    a,b=[Image.open(f).convert('RGB') for f in files]
    diff=ImageChops.difference(a,b)
    box=diff.getbbox(); pixels=sum(n for rgb,n in Counter(diff.getdata()).items() if rgb!=(0,0,0))
    print(box,pixels);print('variants', [f.stem for f in files])
    for i,img in enumerate([a,b]):img.crop(box).save(p/f'variant-{i}.png')
