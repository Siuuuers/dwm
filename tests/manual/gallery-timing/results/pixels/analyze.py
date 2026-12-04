"""Compare captured Windows Gallery pixels and reconstruct earlier crop hashes."""
from pathlib import Path
import hashlib
import csv
import json
import re

import numpy as np
from PIL import Image

root = Path(__file__).resolve().parent
def rect(value):
    x,y,w,h=map(int,re.findall(r'-?\d+',value))
    return x,y,x+w,y+h

def crop(arr, bounds):
    x,y,r,b=bounds
    return arr[y:b,x:r]

def digest(img):
    return hashlib.sha256(img.tobytes()).hexdigest()

def difference(a,b):
    ys,xs=np.where(np.any(a!=b,axis=2))
    if not len(xs): return 0,''
    return len(xs),','.join(str(int(n)) for n in (xs.min(),ys.min(),xs.max()+1,ys.max()+1))

def write(name,rows):
    with (root/name).open('w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)

shots=[]
hashes={}
clock_diffs=[]
pair_diffs=[]
for folder in sorted((root/'windows').iterdir()):
    pair,build,locale=folder.name.split('-')
    meta=json.loads((folder/'metadata.json').read_text())
    old,new,clock=[rect(meta[k]) for k in ('original_crop','corrected_crop','clock_rect')]
    native=np.array(Image.open(folder/'native.png'))
    assert digest(crop(native,old))==meta['native_hash']
    reference=np.array(Image.open(folder/'fixed-47.png'))
    for path in sorted(folder.glob('fixed-*.png')):
        minute=int(path.stem.split('-')[1])
        img=np.array(Image.open(path))
        before=digest(crop(img,old))
        after=digest(crop(img,new))
        hashes.setdefault((locale,before),set()).add(minute)
        shots.append(dict(pair=pair,build=build,locale=locale,minute=minute,old_crop_hash=before,records_hash=after))
        count,bbox=difference(reference,img)
        x,y,r,b=clock
        outside=np.any(reference!=img,axis=2)
        outside[y:b,x:r]=False
        clock_diffs.append(dict(pair=pair,build=build,locale=locale,minute=minute,changed_pixels=count,bounds=bbox,outside_clock=int(outside.sum())))
        if build=='base':
            other=np.array(Image.open(folder.parent/f'{pair}-draft-{locale}'/path.name))
            count,bbox=difference(img,other)
            pair_diffs.append(dict(pair=pair,locale=locale,minute=minute,full_image_pixels_changed=count,bounds=bbox,records_pixels_changed=difference(crop(img,new),crop(other,new))[0]))
write('captures.csv',shots)
write('clock-differences.csv',clock_diffs)
write('build-differences.csv',pair_diffs)
mapped=[]
for r in json.loads((root/'prior-windows.json').read_text()):
    times=sorted(hashes.get((r['locale'],r['record_sha']),set()))
    mapped.append(dict(pair=r['pair'],build=r['build'],locale=r['locale'],earlier_hash=r['record_sha'],matched_minutes=' '.join(map(str,times))))
write('reconstruction.csv',mapped)
print('Earlier captures reproduced',sum(bool(r['matched_minutes']) for r in mapped),'of',len(mapped))
print('Largest same-clock build difference',max(r['full_image_pixels_changed'] for r in pair_diffs))
print('Largest difference outside clock',max(r['outside_clock'] for r in clock_diffs))
print('Corrected Records hashes per language',{loc:len({r['records_hash'] for r in shots if r['locale']==loc}) for loc in ['en','ja']})
