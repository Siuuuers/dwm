from pathlib import Path
import sys,json,csv
from statistics import median
root=Path(sys.argv[1])
n=int(sys.argv[2]) if len(sys.argv)>2 else 6
differences=[]
table=[]
samples=[]
for route in ('empty','full','dual'):
    ref={}
    totals={}
    for pair in range(1,n+1):
        for v in ('base','draft'):
            lines=(root/f'{v}-{route}-{pair}.log').read_text().splitlines()
            assert not any('SCRIPT ERROR' in l or l.startswith('ERROR:') for l in lines)
            if route!='empty':assert 'Verified original manual slot bytes' in lines
            events=[json.loads(l[7:]) for l in lines if l.startswith('SELECT ')]
            keys=['slot:2','slot:5','quick','autosave','slot:4','slot:7','slot:3','slot:6','slot:1']
            assert [(r['mode'],r['key']) for r in events]==[(m,k) for m in ('save','load') for k in keys]
            navigation=[json.loads(l[9:]) for l in lines if l.startswith('KEYBOARD ')]
            assert [(r[0],r[1]) for r in navigation]==[(m,k) for m in ('save','load') for k in ('quick','slot:3')]
            ref.setdefault('keyboard',navigation)
            assert ref['keyboard']==navigation
            for r in events:
                tag=r['mode'],r['key']
                assert r['line']==('line.Day1.one' if route=='empty' else 'line.Day7.untouched.impulse.004')
                assert len(r['rows'])==9 and {k for k,x in r['rows'].items() if x[0]}=={r['key']}
                assert len(r['actions'])==(1 if r['mode']=='save' else 2)
                proof={k:value for k,value in r.items() if k not in ['drawn_us','dispatch_us']}
                ref.setdefault(tag,proof)
                mismatch=[k for k in proof if proof[k]!=ref[tag][k]]
                if mismatch:
                    differences.append(dict(route=route,pair=pair,revision=v,mode=tag[0],key=tag[1],fields=mismatch))
                    assert sys.argv[-1]=='diagnose' and mismatch==['pixels'], (route,pair,v,tag,mismatch)
                samples.append(dict(route=route,pair=pair,revision=v,mode=r['mode'],key=r['key'],dispatch_us=r['dispatch_us'],drawn_us=r['drawn_us']))
            for m in ('save','load'):
                for metric in ('dispatch_us','drawn_us'):
                    totals[pair,v,m,metric]=median(r[metric] for r in events if r['mode']==m)/1000
    for m in ('save','load'):
        for metric in ('dispatch_us','drawn_us'):
            a,b=([totals[pair,v,m,metric] for pair in range(1,n+1)] for v in ('base','draft'))
            table.append(dict(route=route,mode=m,metric=metric.replace('_us','_ms'),base=median(a),draft=median(b),faster_pairs=sum(x>y for x,y in zip(a,b)),differences_ms=[round(y-x,3) for x,y in zip(a,b)]))
(root/'mismatches.json').write_text(json.dumps(differences,indent=2)+'\n')
(root/'results.json').write_text(json.dumps(table,indent=2)+'\n')
with (root/'samples.csv').open('w',newline='') as f:
 w=csv.DictWriter(f,fieldnames=samples[0]);w.writeheader();w.writerows(samples)
for r in table: print(r['route'],r['mode'],r['metric'],round(r['base'],2),round(r['draft'],2),r['faster_pairs'])
