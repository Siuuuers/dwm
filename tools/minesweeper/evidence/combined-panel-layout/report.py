from pathlib import Path
from statistics import median
import json
root=Path(__file__).resolve().parent
state=None
def records(p,tag):
    return [json.loads(line[len(tag)+1:]) for line in p.read_text().splitlines() if line.startswith(tag+' ')]
def check(p):
    global state
    row,=records(p,'FIRST_DRAW')
    times=[row.pop(k)/1000 for k in ('dispatch','draw')]
    if state is None: state=row
    assert row==state
    s=p.read_text()
    assert 'RETURNED line.Day1.011' in s
    assert 'Verified original manual slot bytes' in s or 'VERIFIED_REVEAL action-' in s
    return times
def med(rows):
    return [round(median(v),3) for v in zip(*rows)]
for plat,folder in [('Linux','action'),('Windows','windows')]:
    print(plat,'median milliseconds for input dispatch and click to frame; paired frame wins vs original')
    draws={}
    for v in ('base','foresight','head','combined'):
        rows=[check(root/folder/f'{v}-{i}.log') for i in range(1,5)]
        draws[v]=[r[1] for r in rows]
        print(v,med(rows),sum(x<y for x,y in zip(draws[v],draws['base'])),'/4')
    for v in ('foresight','head'):
        print('combined vs',v,sum(x<y for x,y in zip(draws['combined'],draws[v])),'/4 faster')
semantic=None
for v in ('base','unfixed','combined'):
    flags=[[],[]]; costs=[[],[]]; hits=[[],[]]
    for i in range(1,4):
        p=root/'follow'/f'{v}-{i}.log';check(p)
        rows=records(p,'FLAG')
        assert len(rows)==2 and rows[0][3]!=rows[1][3]
        values=[r[2:] for r in rows]
        if semantic is None:semantic=values
        assert semantic==values
        for j,r in enumerate(rows):flags[j].append([r[0]/1000,r[1]/1000])
        rows=records(p,'LAYOUT')
        assert len(rows)==2
        for j,(varied,us,n,h) in enumerate(rows):
            assert int(varied)==j and n==80
            costs[j].append(us/n);hits[j].append(h)
    print(v,'successive flag clicks, dispatch/frame ms',[med(rows) for rows in flags])
    print(v,'same facts / alternating foresight, median microseconds per layout call',[round(median(series),2) for series in costs], 'retained identities out of 80',hits)
print('Flag command, mark, accessible cell name, mine estimate, board digest per click',semantic)
print('Matched first reveal',state)
captures=[]
for v in ('base','combined'):
    path=root/'pixels'/f'{v}-1.log'
    check(path)
    rows=records(path,'VISIBLE')
    assert len(rows)==4 and len(set(row[0][1] for row in rows))>=3
    assert all(len(row[0])==2 and len(row[0][1])==64 and len(row[1])==64 for row in rows)
    captures.append(rows)
assert captures[0]==captures[1]
print('Matched full visible panel and all cell accessibility metadata before reveal, after reveal, after flag and after unflag:',captures[0])
