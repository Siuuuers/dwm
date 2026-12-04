from pathlib import Path
from statistics import median
import csv,json
root=Path(__file__).parent
out=[];raw=[]
for lang in ['en','dual']:
    proof=None
    buckets={}
    for v in ['base','joint','draft']:
        buckets[v]=[[],[]]
        for i in range(1,7):
            lines=(root/f'{v}-{lang}-{i}.log').read_text().splitlines()
            assert 'Verified original manual slot bytes' in lines and not any('SCRIPT ERROR' in s or s.startswith('ERROR:') for s in lines)
            rows=[json.loads(l[8:]) for l in lines if l.startswith('HISTORY ')]
            assert [r['trial'] for r in rows]==list(range(4))
            for r in rows:
                ident=[r[k] for k in ['line','rows','pixels','scroll','text_hash']]
                if proof is None: proof=ident
                assert ident==proof and r['rows']==(47 if lang=='en' else 94)
                raw.append(dict(version=v,case=lang,pair=i,**r))
            buckets[v][0].append(rows[0]['open_ms'])
            buckets[v][1].append(median(r['open_ms'] for r in rows[1:]))
    for ix,name in enumerate(['first','repeat']):
        data={k:v[ix] for k,v in buckets.items()}
        row=dict(route=lang,opening=name,**{v:median(a) for v,a in data.items()})
        for v in ['base','joint']:row[v+'_wins']=sum(y<x for x,y in zip(data[v],data['draft']))
        out.append(row)
with (root/'samples.csv').open('w',newline='') as f:
    w=csv.DictWriter(f,fieldnames=raw[0]);w.writeheader();w.writerows(raw)
(root/'results.json').write_text(json.dumps(out,indent=2)+'\n')
