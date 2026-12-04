from pathlib import Path
import json,csv,sys
from statistics import median
root=Path(sys.argv[1]) if len(sys.argv)>1 else Path.cwd()
cases=sys.argv[2:] or ['1','7']
samples=[]
out=[]
for day in cases:
    proof=None
    agg={}
    for v in ('base','draft'):
        for n in range(1,7):
            lines=(root/f'{v}-{day}-{n}.log').read_text().splitlines()
            assert not any('SCRIPT ERROR' in l or l.startswith('ERROR:') for l in lines)
            rs=[json.loads(l[7:]) for l in lines if l.startswith('DRAWER ')]
            assert [r['trial'] for r in rs]==[0,1,2,3]
            if day!='1':assert 'Verified original manual slot bytes' in lines
            for r in rs:
                assert len(r['labels'])==9 and r['focus']=='Drawer2' and r['line']==('line.Day1.one' if day=='1' else 'line.Day7.untouched.impulse.004')
                check=[r[k] for k in ('labels','pixels','focus','line')]
                if proof is None:proof=check
                assert check==proof,(v,day,n,r['trial'])
                samples.append({k:r[k] for k in ['trial','dispatch_ms','open_ms','pixels','focus','line']}|dict(revision=v,pair=n,route=day))
            for key in ['dispatch_ms','open_ms']:
                agg[v,n,key,'first']=rs[0][key]
                agg[v,n,key,'repeat']=median(r[key] for r in rs[1:])
    for key in ['dispatch_ms','open_ms']:
        for stage in ('first','repeat'):
            a,b=([agg[v,n,key,stage] for n in range(1,7)] for v in ('base','draft'))
            delta=[round(y-x,3) for x,y in zip(a,b)]
            out.append(dict(route=day,metric=key,opening=stage,base=median(a),draft=median(b),wins=sum(d<0 for d in delta),paired_ms=delta))
with (root/'samples.csv').open('w',newline='') as f:
    w=csv.DictWriter(f,fieldnames=samples[0]);w.writeheader();w.writerows(samples)
(root/'results.json').write_text(json.dumps(out,indent=2)+'\n')
print(json.dumps(out,indent=2))
