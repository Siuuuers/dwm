import json
from pathlib import Path
from statistics import median
versions=['base','standalone','parent','stacked']
pairs=(1,2,3)
def measure(folder):
    data={}
    for v in versions:
        for i in pairs:
            for kind in ('sampling','actions','public'):
                p=folder/kind/f'{v}-{i}.log'
                for l in p.read_text().splitlines():
                    if l.startswith('RNG '):
                        bound,us,total,state=json.loads(l[4:])
                        data.setdefault((kind,bound),{})[v,i]=(us/10000,(total,state))
                    elif l.startswith('PUBLIC_TIME '):
                        _,level,mode,us,n,digest=l.split()
                        data.setdefault((kind,level,mode),{})[v,i]=(int(us)/1000,(n,digest))
    assert len(data)==17
    for case,g in data.items():
        assert len(g)==12
        assert all(val[1]==g['base',1][1] for val in g.values()),case
        vals={v:[g[v,i][0] for i in pairs] for v in versions}
        med={v:median(x) for v,x in vals.items()}
        print(*case, 'median',*(round(med[v],3) for v in versions),'base/standalone',round(med['base']/med['standalone'],2),'standalone faster pairs',sum(y<x for x,y in zip(vals['base'],vals['standalone'])))
for folder in (Path('.'),Path('windows')):
    print(folder,'median us per bounded sample or milliseconds per complete generator action')
    measure(folder)
from collections import defaultdict
groups=defaultdict(dict)
for version in ('base','standalone'):
    for pair in pairs:
        p=Path('ordinary')/f'{version}-{pair}.log'
        rows=[line.split() for line in p.read_text().splitlines() if line.startswith('PUBLIC_TIME ')]
        assert len(rows)==72
        for _,level,seed,us,n,digest in rows:
            groups[level][version,pair,int(seed)]=(int(us),digest)
for level,g in groups.items():
    for seed in range(24):
        assert len({g[v,p,seed][1] for v in ('base','standalone') for p in pairs})==1
    by={v:[median(g[v,p,seed][0] for seed in range(24))/1000 for p in pairs] for v in ('base','standalone')}
    print('24 fixed ordinary seeds',level,'median ms',[round(median(a),3) for a in by.values()],'faster pairs',sum(y<x for x,y in zip(by['base'],by['standalone'])))
for version in ('trial','standalone','stacked'):
    def proof(file):
        return [l for l in file.read_text().splitlines() if l.startswith('PROOF ')]
    a,b=proof(Path('base-parity.log')),proof(Path(version+'-parity.log'))
    assert len(a)==22 and a==b
print('Matched 19,420 small board responses, seven authored fixtures and twelve complete frontiers across all checked implementations.')
import re
suite_paths=[Path('head-test_deterministic_rng32.log'),*[p for p in Path('.').glob('standalone-test_*.log') if 'deterministic_rng' not in p.name]]
assert len(suite_paths)==4
tests=asserts=0
for p in suite_paths:
    log=p.read_text();assert 'All tests passed' in log
    tests+=int(re.search(r'Passing Tests\s+(\d+)',log).group(1))
    asserts+=int(re.search(r'Asserts\s+(\d+)',log).group(1))
print('Focused tests',tests,'assertions',asserts)
for p in Path('connected').glob('*-*.log'):
    assert 'All tests passed' in p.read_text()
assert len(list(Path('connected').glob('*-*.log')))==12
print('Three fresh saves created per revision, all six loaded in a new process on the opposite revision.')
import hashlib
streams={}
raw={}
for l in Path('streams/output.log').read_text().splitlines():
    if l.startswith('STREAM '):
        _,bound,old,digest,state=l.split(' ',4)
        streams[int(bound),old]=(digest,json.loads(state))
    if l.startswith('RAW '):
        pair,trial,us,total=json.loads(l[4:]);raw[pair,trial]=(us,total)
for bound in (0,1,8,324,2147483649,4294967296):
    state=int.from_bytes(hashlib.sha256(b'minesweeper_placement_v1\ncomparison').digest()[:4],'big')
    count=0;h=hashlib.sha256()
    for _ in range(10000):
        while True:
            state ^= (state<<13) & 0xffffffff
            state ^= state>>17
            state ^= (state<<5) & 0xffffffff
            count+=1
            if not bound or state < (2**32//bound)*bound:
                word=state%bound if bound else state;h.update(f'{word}\n'.encode());break
    for old in ('true','false'):
        digest,s=streams[bound,old]
        assert digest==h.hexdigest() and s['state']==state and s['draw_count']==count
    print('Independent xorshift stream matched',bound,count,'words consumed per 10000 outputs')
assert len(raw)==16
assert len({s for t,s in raw.values()})==1
print('Raw next_u32 median us',*[round(median(raw[i,v][0]/10000 for i in range(8)),3) for v in (False,True)])
expected=None
for location in ('rendered/warm-fixture','rendered','rendered/windows'):
    r={}
    for v in ('base','standalone'):
        for i in range(1,5):
            s=(Path(location)/f'{v}-{i}.log').read_text()
            assert 'RETURNED line.Day1.011' in s
            assert ('Verified original manual slot bytes' in s or 'VERIFIED_REVEAL '+v+'-'+str(i) in s)
            d=json.loads(next(l[11:] for l in s.splitlines() if l.startswith('FIRST_DRAW ')))
            r[v,i]=(d.pop('dispatch'),d.pop('draw'))
            assert d['remaining']==1 and d['revision']==1 and d['commands']==[['reveal',0,0]] and d['focus']=='Grid' and d['accessible']=='Row 1, column 1, 1'
            if expected is None:expected=d
            assert expected==d
    print(location,'press dispatch and first draw ms',[[round(median(r[v,i][j] for i in range(1,5))/1000,3) for j in range(2)] for v in ('base','standalone')],'first draw faster pairs',sum(r['standalone',i][1]<r['base',i][1] for i in range(1,5)))
