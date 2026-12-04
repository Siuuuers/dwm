from pathlib import Path
from statistics import median
import json
root=Path(__file__).resolve().parent
cases={'first flag':[0], 'first unflag':[1], 'repeat flag':range(2,12,2), 'repeat unflag':range(3,12,2)}
expected={}
def read(path,tag):
    return [json.loads(s[len(tag)+1:]) for s in path.read_text().splitlines() if s.startswith(tag+' ')]
def load(folder,v,i):
    p=root/folder/f'{v}-{i}.log'
    first,=read(p,'FIRST_DRAW')
    for k in ('dispatch','draw'): first.pop(k)
    assert first==expected.setdefault('first',first)
    s=p.read_text()
    assert 'RETURNED line.Day1.011' in s and ('Verified original manual slot bytes' in s or 'VERIFIED_REVEAL action-' in s)
    rows=read(p,'FLAG')
    assert len(rows)==12
    for index,r in enumerate(rows):
        assert r[0]==index and sum(r[1:4])==r[4] and min(r[1:5])>=0
        assert r[5]==['flag' if index%2==0 else 'unflag',1,index+1] and r[-1] and r[-2]==index+2
        assert r[5:]==expected.setdefault(index,r[5:])
    return rows
def center(values):
    return [median(col) for col in zip(*values)]
def fmt(values):
    return '/'.join(f'{v/1000:.2f}' for v in values)
for platform,folder in [('Linux','action'),('Windows','windows')]:
    data={v:[load(folder,v,i) for i in range(1,7)] for v in ('base','combined')}
    print(platform, 'Dispatch / dispatch end to pre-draw / pre-draw to post-draw / click to frame (ms). Paired frame and dispatch wins, per-pair frame changes (ms).')
    for name,indices in cases.items():
        blocks={v:[center([launch[j][1:5] for j in indices]) for launch in runs] for v,runs in data.items()}
        pairs=list(zip(blocks['base'],blocks['combined']))
        delta=[round((b[-1]-a[-1])/1000,2) for a,b in pairs]
        print(name, fmt(center(blocks['base'])), '->',fmt(center(blocks['combined'])),sum(b[-1]<a[-1] for a,b in pairs),'/6 frame;',sum(b[0]<a[0] for a,b in pairs),'/6 dispatch;',delta)
print('Linux instrumented, three launches per build. Owner total / owner preflight / board dispatch / owner remainder / panel presentation / panel layout / register presentation / worksheet presentation, ms')
for v in ('base','combined'):
    runs=[]
    for n in range(1,4):
        load('profile',v,n)
        records=read(root/'profile'/f'{v}-{n}.log','PROFILE')
        assert len(records)==12
        samples=[]
        for j,(i,owner,view,parts,board) in enumerate(records):
            assert i==j and len(parts)==10 and len(board)==2 and owner>=sum(board)>0
            samples.append([owner,*board,owner-sum(board),view,parts[1],parts[3],parts[5]])
        runs.append(samples)
    for name,indices in cases.items():
        print(v,name,fmt(center([center([run[j] for j in indices]) for run in runs])))
print('Verified first reveal and all 12 flag/unflag commands, marks, estimates, board digests, focus, accessibility names, revisions, caption return and manual slot bytes.')
route=[1,2,9,10,8,16,16,8,10,9,2,1]
semantics={}
for platform,folder in [('Linux','route'),('Windows','route/windows')]:
    runs={}
    for v in ('base','combined'):
        runs[v]=[]
        for n in range(1,5):
            p=root/folder/f'{v}-{n}.log'
            rows=read(p,'FLAG')
            first,=read(p,'FIRST_DRAW')
            for k in ('draw','dispatch'):first.pop(k)
            assert first==expected['first']
            text=p.read_text()
            assert len(rows)==12 and 'RETURNED line.Day1.011' in text and ('Verified original manual slot bytes' in text or 'VERIFIED_REVEAL action-' in text)
            for j,r in enumerate(rows):
                assert r[5]==['flag' if j<6 else 'unflag',route[j],j+1]
                assert r[6]==('flag' if j<6 else 'none') and r[8]==(10-j if j<6 else j)
                assert r[-1] and r[-2]==j+2 and sum(r[1:4])==r[4] and min(r[1:5])>=0
                assert r[5:]==semantics.setdefault(j,r[5:])
            runs[v].append(rows)
    print(platform,'six different cells then reverse clear, dispatch / before pre-draw / pre-to-post / first drawn frame, ms')
    for name,ids in [('place six',range(6)),('clear six',range(6,12))]:
        b,c=([center([launch[j][1:5] for j in ids]) for launch in runs[v]] for v in ('base','combined'))
        print(name,fmt(center(b)),'->',fmt(center(c)),sum(y[-1]<x[-1] for x,y in zip(b,c)),'/4 faster frames;',sum(y[0]<x[0] for x,y in zip(b,c)),'/4 faster dispatch')
