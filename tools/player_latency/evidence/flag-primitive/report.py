import csv
import json
from pathlib import Path
from statistics import median
from zipfile import ZipFile

r = Path(__file__).resolve().parent
kinds = ['plain','flags','numbers','both']
points = {}
facts = {}
pixels = {}
def write(name,header,rows):
    with (r/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(header);w.writerows(rows)

def record(v,host,rev,round_no,timed):
    assert v['engine'].startswith('4.6.3') and not v['cached'] and v['retouch']
    assert v['rules_0'][2:]==v['rules_1'][2:] and v['pixels']==v['redraw_pixels']
    assert v['order']==kinds[round_no:]+kinds[:round_no]
    for k,case in v['cases'].items():
        assert case['counts']==[81 if k in ('flags','both') else 0,81 if k in ('numbers','both') else 0]
        assert facts.setdefault(k,case['facts'])==case['facts']
        pixels.setdefault((host,rev,k),set()).add(case['pixels'])
        assert len(case['samples'])==24 and min(case['samples'])>0
        if timed:
            key=(host,rev,round_no+1,k)
            assert key not in points
            points[key]=median(case['samples'])/1000

def load(tag,name):
    if not (r/'logs.zip').exists():return json.loads((r/name).read_text())
    with ZipFile(r/'logs.zip') as archive:
        member=next(n for n in archive.namelist() if n.endswith('_Measure cold panels in source and release.txt'))
        lines=archive.read(member).decode('utf-8-sig').splitlines()
    values=[json.loads(l.split(tag+' ',1)[1]) for l in lines if tag+' {' in l]
    (r/name).write_text(json.dumps(values,indent=2)+'\n')
    return values

builds=load('PANEL_BUILD','builds.json')
assert len(builds)==3 and len({b['exe'] for b in builds})==1
trials=load('PANEL_TRIAL','trials.json')
assert [t['n'] for t in trials]==list(range(1,16))
names={'base':'86604a57','fast':'724','draft':'prototype'}
archive={}
for t in trials:
    v=t['result']; rev=names[t['variant']]; release=t['mode']=='release'
    assert v['compiled'] and v['template']==release
    hashes=v['resources']
    assert len(hashes)==4 and all(len(h)==64 for h in hashes.values())
    if not release:archive[rev]=hashes
    elif rev=='prototype':
        for path,h in hashes.items():
            assert (archive[rev][path]!=h)==path.endswith('/MinesweeperCell.gd')
    else: assert archive[rev]==hashes
    record(v,'Windows release' if release else 'archive audit',rev,(t['n']-4)//3 if release else 0,release)
for i in range(1,9):
    p,=r.glob(f'a{i}-*.json')
    rev='724' if 'parent' in p.stem else 'prototype'
    record(json.loads(p.read_text()),'Linux editor',rev,(i-1)//2,True)
assert len(points)==80 and all(len(s)==1 for s in pixels.values())
write('pixel-checks.csv',['host','board','724_digest','prototype_digest','identical'],[
    [host,k,next(iter(pixels[host,'724',k])),next(iter(pixels[host,'prototype',k])),pixels[host,'724',k]==pixels[host,'prototype',k]]
    for host in ('Windows release','Linux editor') for k in kinds])
write('samples.csv',['host','revision','round','board','ms'],[(*key,t) for key,t in points.items()])
rows=[];pairs=[]
for host in ('Windows release','Linux editor'):
    for k in kinds:
        for rev in (['86604a57'] if host=='Windows release' else [])+['724','prototype']:
            vals=[points[host,rev,i,k] for i in range(1,5)]
            rows.append([host,k,rev,median(vals),min(vals),max(vals)])
        ds=[points[host,'prototype',i,k]-points[host,'724',i,k] for i in range(1,5)]
        pairs.append([host,k,median(ds),min(ds),max(ds),sum(d<0 for d in ds)])
write('results.csv',['host','board','revision','median_ms','min_ms','max_ms'],rows)
write('paired.csv',['host','board','median_diff_ms','min_diff_ms','max_diff_ms','prototype_faster_rounds'],pairs)
