import json, csv
from pathlib import Path
from statistics import median
here=Path(__file__).parent
columns=('line','rows','scroll','pixels','text_hash')
proof={}
raw=[]
table=[]
for lang,labels in [('en',47),('dual',94)]:
    costs=[]
    for i in range(1,4):
        logfile=(here/f'profile-{lang}-{i}.log').read_text().splitlines()
        cost=[json.loads(s[5:]) for s in logfile if s.startswith('COST ')]
        assert len(cost)==1 and len(cost[0])==6
        costs.append(cost[0])
    print(lang, 'median label construction stages (ms)', [round(median(col)/1000,2) for col in zip(*costs)])
    values={}
    for version in ['joint','experiment']:
        for i in range(1,7):
            lines=(here/f'{version}-{lang}-{i}.log').read_text().splitlines()
            assert 'Verified original manual slot bytes' in lines
            assert not any('SCRIPT ERROR' in s or s.startswith('ERROR:') for s in lines)
            records=[json.loads(s[8:]) for s in lines if s.startswith('HISTORY ')]
            assert [r['trial'] for r in records]==[0,1,2,3]
            for r in records:
                identity=[r[k] for k in columns]
                assert identity==proof.setdefault(lang,identity) and r['rows']==labels
                raw.append(dict(language=lang,version=version,pair=i,**r))
            for name in ['open_ms','dispatch_ms']:
                values[version,i,name,'first']=records[0][name]
                values[version,i,name,'repeat']=median(r[name] for r in records[1:])
    for n in ['open_ms','dispatch_ms']:
        for op in ['first','repeat']:
            a,b=([values[v,i,n,op] for i in range(1,7)] for v in ['joint','experiment'])
            table.append(dict(language=lang,metric=n,opening=op,joint_ms=median(a),experiment_ms=median(b),wins=sum(y<x for x,y in zip(a,b)),paired_ms=[round(y-x,3) for x,y in zip(a,b)]))
with (here/'samples.csv').open('w',newline='') as f:
    w=csv.DictWriter(f,fieldnames=raw[0]);w.writeheader();w.writerows(raw)
(here/'results.json').write_text(json.dumps(table,indent=2)+'\n')
for row in table: print(row)
