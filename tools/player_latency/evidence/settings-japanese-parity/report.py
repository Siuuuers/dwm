from pathlib import Path
import csv,json,hashlib
from collections import defaultdict
from PIL import Image,ImageChops
root=Path(__file__).resolve().parent
def focus(path):
    text=path.read_text()
    assert 'Verified original manual slot bytes' in text
    rows=[json.loads(s.partition(' ')[2]) for s in text.splitlines() if s.startswith('FOCUS_MOVE ')]
    assert len(rows)==26
    return rows
def key(row):return row[0],row[2]
def sha(img):return hashlib.sha256(img.tobytes()).hexdigest()
baseline=defaultdict(set); draft=defaultdict(set)
fresh={};reference=None
for group,paths in [('prior-base',sorted((root/'prior').glob('*base-*.log'))+sorted((root/'prior/captures').glob('base-*.log'))),('prior-draft',sorted((root/'prior').glob('*trial-*.log'))+sorted((root/'prior/captures').glob('trial-*.log'))),('fresh-base',sorted(root.glob('base-*.log')))]:
    assert len(paths)==(12 if group=='fresh-base' else 6)
    for path in paths:
        rows=focus(path)
        facts=[r[:3]+r[5:-1] for r in rows]
        if reference is None:reference=facts
        assert facts==reference
        for r in rows:
            k=key(r)
            (draft if group=='prior-draft' else baseline)[k].add(r[-1])
            if group=='fresh-base':
                fresh.setdefault((k,r[-1]),[]).append(path.stem)
                if k[0] in (0,2,4,8,10,12):
                    f=path.with_name(f'{path.stem}-{k[0]}-{int(k[1])}.png')
                    assert sha(Image.open(f))==r[-1]
assert set(baseline)==set(draft)
summary=[]
for k in sorted(draft):
    for h in sorted(draft[k]):
        summary.append([*k,h,h in baseline[k],','.join(fresh.get((k,h),[]))])
with (root/'parity.csv').open('w',newline='') as f:
    writer=csv.writer(f);writer.writerow(['step','enter','draft_rgba_sha256','seen_on_original','matching_new_original_launches']);writer.writerows(summary)
print('Stages',len(draft),'distinct stage/hash combinations',len(summary),'observed on original',sum(r[3] for r in summary),'stages with unmatched draft images',sorted(set(r[0] for r in summary if not r[3])))
a,b=[Image.open(root/'prior/captures'/f'{v}-1-4-1.png') for v in ('base','trial')]
delta=ImageChops.difference(a,b)
print('Earlier worst-case delta: changed pixels',sum(n for n,c in delta.getcolors(delta.width*delta.height) if any(c)), 'bounding box',delta.convert('RGB').getbbox(),'RGBA maxima',[t[1] for t in delta.getextrema()])
print('Fresh original examples of earlier draft Accessibility image',fresh.get(((4,True),sha(b)),[]))
