from pathlib import Path
from statistics import median
import json
root=Path(__file__).resolve().parent
truth={}
def records(p,k):
    return [json.loads(s[len(k)+1:]) for s in p.read_text().splitlines() if s.startswith(k+' ')]
def checked(p):
    first,=records(p,'FIRST_DRAW')
    for k in ('draw','dispatch'):first.pop(k)
    assert truth.setdefault('reveal',first)==first
    raw=p.read_text()
    assert 'RETURNED line.Day1.011' in raw and ('Verified original manual slot bytes' in raw or 'VERIFIED_REVEAL' in raw)
    marks=records(p,'FLAG')
    assert len(marks)==12
    for i,row in enumerate(marks):
        assert row[0]==i and row[5]==['unflag' if i%2 else 'flag',1,i+1] and row[-1] and row[-2]==i+2
        assert row[5:]==truth.setdefault(i,row[5:]) and row[4]==sum(row[1:4])
    return marks
def mid(rows):return [median(c) for c in zip(*rows)]
def fmt(row):return '/'.join(f'{v:.2f}' for v in row)
for platform,folder,microfolder in [('Linux','action','micro'),('Windows','windows','micro/windows')]:
    print(platform,'eight-by-eight board, median dispatch / click to drawn frame (ms); paired frame wins vs original')
    for group,idx in [('first flag',[0]),('first unflag',[1]),('repeat flag',range(2,12,2)),('repeat unflag',range(3,12,2))]:
        frames={}
        for v in ('base','trial','combined','together'):
            blocks=[]
            for i in range(1,5):
                rows=checked(root/folder/f'{v}-{i}.log')
                blocks.append(mid([[rows[j][k]/1000 for k in (1,4)] for j in idx]))
            frames[v]=[b[1] for b in blocks]
            print(group,v,fmt(mid(blocks)),sum(x<y for x,y in zip(frames[v],frames['base'])),'/4')
    print('Isolated adoption: board cells, median microseconds per fresh projection: original, candidate and ratio')
    times={}
    for v in ('base','trial'):
        blocks=[]
        for i in range(1,5):
            rows=records(root/microfolder/f'{v}-{i}.log','ADOPT')
            assert [r[1] for r in rows]==[64,256,484] and all(r[3]==64 for r in rows)
            for tier,n,t,size,digest in rows: assert truth.setdefault(tier,digest)==digest
            blocks.append([r[2]/r[3] for r in rows])
        times[v]=mid(blocks)
    for n,a,b in zip([64,256,484],times['base'],times['trial']):print(n,round(a,2),round(b,2),round(a/b,2))
print('Instrumented Linux repeated flag / unflag, microseconds. Preflight, issue transaction, apply command, success check, read state and project, adopt and bind routine context, settlement and return setup. Nested read phases: token and state, preconditions, public board query, configuration, routine metrics, freeze identity.')
for v in ('base','combined','trial'):
    launches=[]
    for i in range(1,4):
        p=root/'profile'/f'{v}-{i}.log';checked(p)
        rows=records(p,'BOARD_PARTS')
        assert [r[0] for r in rows]==list(range(12)) and all(len(r[1])==7 and len(r[2])==6 for r in rows)
        launches.append(rows)
    for parity in (0,1):
        blocks=[mid([row[1]+row[2] for row in rows if row[0]>=2 and row[0]%2==parity]) for rows in launches]
        print(v,'unflag' if parity else 'flag',fmt(mid(blocks)))
visible=[]
for v in ('base','trial','together'):
    p=root/'pixels'/f'{v}-1.log'
    rows=records(p,'VISIBLE')
    assert len(rows)==4 and len(set(r[0][1] for r in rows))==4
    assert all(len(r[0][1])==64 and len(r[1])==64 for r in rows)
    assert 'RETURNED line.Day1.011' in p.read_text() and 'Verified original manual slot bytes' in p.read_text()
    visible.append(rows)
assert visible.count(visible[0])==3
print('Four full-panel pixel hashes and all 64 cell labels/descriptions matched before reveal, after reveal, after flag, and after unflag.')
