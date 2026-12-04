import json,csv,re
from pathlib import Path
from statistics import median
p=Path(__file__).parent
lines=(p/'records.log').read_text().splitlines()
records=[m[1] for line in lines if (m:=re.search(r'\S+Z ((?:BUILD|SAMPLE|HISTORY|ACCESS) .+)$',line))]
it=iter(records)
for v,sha in [('base','86604a57'),('joint','9bc8d1df'),('draft','4c1d0072')]:
    row=json.loads(next(it)[6:]);assert row['version']==v and row['commit'].startswith(sha)
orders=['base joint draft','joint draft base','draft base joint','draft joint base','joint base draft','base draft joint']
raw=[]
metrics={}
proof={}
for pair,order in enumerate(orders,1):
    for version in order.split():
        for case,labels in [('day1',1),('day7',47),('dual',94)]:
            assert next(it)==f'SAMPLE {case} {version} {pair}'
            rows=[]
            for i in range(4):
                l=next(it);assert l.startswith('HISTORY ')
                r=json.loads(l[8:]);assert r['trial']==i and r['rows']==labels and r['line']==('line.Day1.one' if case=='day1' else 'line.Day7.untouched.impulse.004')
                identity=[r[k] for k in ['line','rows','pixels','text_hash','scroll']]
                assert identity==proof.setdefault(case,identity)
                rows.append(r);raw.append(dict(pair=pair,version=version,route=case,**r))
            for k in ['open_ms','dispatch_ms']:
                metrics[version,pair,case,k,'first']=rows[0][k]
                metrics[version,pair,case,k,'repeat']=median(r[k] for r in rows[1:])
access=[json.loads(l[7:]) for l in it if l.startswith('ACCESS ')]
assert len(access)==24
seen={}
for row in access:
    assert row['expected']==row['rows'] and row['count']==len(row['rows'])>0 and row['close']==1
    assert seen.setdefault((row['locale'],row['position']),row['expected'])==row['expected']
assert len({(r['locale'],r['version'],r['trial']) for r in access})==24
(p/'native-checks.jsonl').write_text(''.join(json.dumps(r)+'\n' for r in access))
with (p/'samples.csv').open('w',newline='') as f:
    w=csv.DictWriter(f,fieldnames=raw[0]);w.writeheader();w.writerows(raw)
out=[]
for case in ('day1','day7','dual'):
 for k in ['open_ms','dispatch_ms']:
    for op in ['first','repeat']:
        stats={v:[metrics[v,i,case,k,op] for i in range(1,7)] for v in ['base','joint','draft']}
        row=dict(route=case,metric=k,opening=op,**{v:median(vals) for v,vals in stats.items()})
        for v in ['base','joint']:
            deltas=[round(y-x,3) for x,y in zip(stats[v],stats['draft'])]
            row[v+'_wins']=sum(d<0 for d in deltas);row[v+'_deltas']=deltas
        out.append(row)
(p/'results.json').write_text(json.dumps(out,indent=2)+'\n')
for row in out:
 if row['metric']=='open_ms':print(row)
