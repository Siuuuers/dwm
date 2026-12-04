from pathlib import Path
from statistics import median
import json
root=Path(__file__).resolve().parent
truth={}
def read(path,key):
    return [json.loads(s[len(key)+1:]) for s in path.read_text().splitlines() if s.startswith(key+' ')]
def stable(key,val):
    assert truth.setdefault(key,val)==val,key
def checked(p):
    text=p.read_text(); assert 'RETURNED line.Day1.011' in text and ('Verified original manual slot bytes' in text or 'VERIFIED_REVEAL ' in text)
    first,=read(p,'FIRST_DRAW');first.pop('dispatch');first.pop('draw');stable('first',first)
    marks=read(p,'FLAG')
    for i,r in enumerate(marks):
        assert r[0]==i and r[5]==['flag' if i%2==0 else 'unflag',1,i+1] and r[-1] and r[-2]==i+2
        stable(('flag',i),r[5:])
    return marks
def mid(rows):return [median(s) for s in zip(*rows)]
def comparison(a,b):
    return ' / '.join(f'{v:.2f}' for v in mid(a))+' -> '+' / '.join(f'{v:.2f}' for v in mid(b))+'; '+str(sum(y[-1]<x[-1] for x,y in zip(a,b)))+'/'+str(len(a))+' pairs faster to frame'
for platform,actions,route,micro in [('Linux','action','route','micro'),('Windows','windows','route/windows','windows')]:
    print(platform,'median dispatch and click-to-frame (ms), original -> draft')
    action_samples={}
    route_samples={}
    move_samples={}
    for v in ['base','trial']:
        action_samples[v]=[]
        for i in range(1,7):
            rows=checked(root/actions/f'{v}-{i}.log'); assert len(rows)==12
            action_samples[v].append(rows)
        route_samples[v]=[]; move_samples[v]=[]
        for i in range(1,5):
            path=root/route/f'{v}-{i}.log';assert len(checked(path))==1
            rows=read(path,'MOVE');assert [r[0] for r in rows]==['chord','reveal']
            for r in rows:stable(r[0],r[3:])
            assert rows[0][5]==[0,8,9] and rows[1][5]==[0,4,8,9]
            route_samples[v].append(rows)
            data=read(root/micro/f'{v}-{i}.log','MOVES')
            assert len(data)==6
            for tier,atomic,elapsed,n,digest,size in data:
                assert n==32 and size==35 and elapsed>0
                stable(('board',tier),digest)
            move_samples[v].append(data)
    for name,idx in [('first flag',[0]),('first unflag',[1]),('repeat flag',range(2,12,2)),('repeat unflag',range(3,12,2))]:
        print(name,comparison(*[[mid([[r[j][1]/1000,r[j][4]/1000] for j in idx]) for r in action_samples[v]] for v in ['base','trial']]))
    for j in range(2):
        print(['chord','active reveal'][j],comparison(*[[[r[j][1]/1000,r[j][2]/1000] for r in route_samples[v]] for v in ['base','trial']]))
    print(platform,'isolated owner microseconds per active move (original, draft, speedup)')
    for j in range(6):
        tier,atomic=move_samples['base'][0][j][:2]
        vals=[median(r[j][2]/r[j][3] for r in move_samples[v]) for v in ['base','trial']]
        print(tier,'atomic' if atomic else 'separate prepare/commit',*(round(q,2) for q in [*vals,vals[0]/vals[1]]))
print('Linux instrumented: validator calls per move; median time in validator per repeat unflag (µs)')
for v,cnt in [('base',2),('trial',1)]:
    per_launch=[]
    for i in range(1,3):
        p=root/'validation'/f'{v}-{i}.log';assert len(checked(p))==12
        trace=read(p,'VALIDATION');assert len(trace)==12 and all(len(r[1])==cnt and r[2] for r in trace)
        per_launch.append(median(sum(r[1]) for r in trace[3::2]))
    print(v,cnt,median(per_launch))
print('Chording and revealing matched all board and cell accessibility digests across hosts. Cross-version six-flag save/load checks:')
for p in sorted((root/'connected').glob('*-*.log')):
    assert 'All tests passed' in p.read_text()
    print(p.name,next(s.strip() for s in p.read_text().splitlines() if s.startswith('Asserts ')))
pixels=[]
for v in ['base','trial']:
    p=root/'pixels'/f'{v}-1.log';assert len(checked(p))==1
    rows=read(p,'VISIBLE')
    assert len(rows)==5 and len(set(r[1] for r in rows))==5
    for move in read(p,'MOVE'):stable(move[0],move[3:])
    pixels.append(rows)
assert pixels[0]==pixels[1]
print('Matched full visible panel pixels at five stages: before first reveal, first reveal, flag, chord, active reveal.')
for platform,folder in [('Linux','tiers'),('Windows','tiers/windows')]:
    print(platform,'rendered larger boards, median dispatch / click to drawn frame (ms) after ordinary in-game tier selection')
    for tier,width in [('intermediate',16),('expert',22)]:
        stats={}
        for variant in ['base','trial']:
            launches=[]
            for i in range(1,5):
                p=root/folder/f'{tier}-{variant}-{i}.log'
                text=p.read_text()
                assert 'RETURNED line.Day1.011' in text and ('Verified original manual slot bytes' in text or 'VERIFIED_REVEAL ' in text)
                first,=read(p,'FIRST_DRAW');time=[first.pop(k)/1000 for k in ('dispatch','draw')]; stable((tier,'first'),first)
                facts,=read(p,'TIER');stable((tier,'info'),facts)
                assert facts[:3]==[tier,width,width*width] and first['revision']==facts[-1]
                rows=read(p,'FLAG');assert len(rows)==8
                for j,r in enumerate(rows):
                    assert r[0]==j and r[5]==['flag' if j%2==0 else 'unflag',facts[3],j+facts[4]] and r[-1] and r[-2]==j+facts[4]+1
                    stable((tier,j),r[5:])
                launches.append([time, [rows[0][1]/1000,rows[0][4]/1000], [rows[1][1]/1000,rows[1][4]/1000], *[mid([[r[1]/1000,r[4]/1000] for r in rows[2+k::2]]) for k in (0,1)]])
            stats[variant]=launches
        for j,k in enumerate(('first reveal','first flag','first unflag','repeat flag','repeat unflag')):
            print(tier,k,comparison(*[[r[j] for r in stats[v]] for v in ('base','trial')]))
print('Linux larger board instrumented repeated unflag. Board command / panel presentation / panel view validation / layout measurement / worksheet presentation / input-to-pre-draw after dispatch / pre-to-post-draw (ms). Two launches per variant and tier.')
for tier in ['intermediate','expert']:
    for variant in ['base','trial']:
        samples=[]
        for i in range(1,3):
            p=root/'tier-profile'/f'{tier}-{variant}-{i}.log'
            flags=read(p,'FLAG');parts=read(p,'PROFILE')
            assert len(parts)==len(flags)==8 and 'Verified original manual slot bytes' in p.read_text()
            for j,f in enumerate(flags):stable((tier,j),f[5:])
            times=[[d[4][1],d[2],d[3][0],d[3][1],d[3][5],f[2],f[3]] for d,f in zip(parts[3::2],flags[3::2])]
            samples.append(mid(times))
        print(tier,variant,' / '.join(f'{k/1000:.2f}' for k in mid(samples)))
for tier in ['intermediate','expert']:
    for creator in ['base','trial']:
        key=creator+'-'+tier
        hashes=[]
        for step,tag in [('create','FLAG_SAVE'),('load','FLAG_LOAD')]:
            p=root/'tier-saves'/f'{key}-{step}.log'
            assert 'All tests passed' in p.read_text()
            hashes.append(read(p,tag+' '+tier))
        assert len(hashes[0])==1 and len(hashes[0][0])==6 and hashes[0]==hashes[1]
        print(key,'cross-version flags restored in a fresh process',hashes[0][0])
