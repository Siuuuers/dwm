from pathlib import Path
from statistics import median
import json
root=Path(__file__).resolve().parent
state=None
pixels=None
def value(p,key):
    rows=[s.split(' ',1)[1] for s in p.read_text().splitlines() if s.startswith(key+' ')]
    assert len(rows)==1,(key,p)
    return json.loads(rows[0])
def check(p):
    global state
    row=value(p,'FIRST_DRAW')
    times=[row.pop(k)/1000 for k in ('dispatch','draw')]
    if state is None: state=row
    assert row==state
    raw=p.read_text()
    assert 'RETURNED line.Day1.011' in raw and ('Verified original manual slot bytes' in raw or 'VERIFIED_REVEAL action-' in raw)
    return times
def medcols(rows):
    return [round(median(col),3) for col in zip(*rows)]
for platform,folder in [('Linux','action'),('Windows','windows')]:
    samples={}
    for version in ['base','trial']:
        rows=[check(root/folder/f'{version}-{i}.log') for i in range(1,7)]
        samples[version]=rows
        print(platform,version,'median dispatch / first draw ms',medcols(rows))
    print('Paired wins out of six, dispatch / first draw',list(map(sum,zip(*[[y<x for x,y in zip(a,b)] for a,b in zip(samples['base'],samples['trial'])]))))
print('Instrumented Linux medians, microseconds. Panel validation, layout measurement, theme/config, register presentation, scope, worksheet presentation, placement, sheet refresh, availability/focus, signal.')
for version,folder in [('base','.'),('combined','.'),('trial','detail')]:
    parts=[]
    for i in range(1,4):
        path=root/folder/f'{version}-{i}.log'
        check(path)
        detail=value(path,'DETAIL')
        assert detail[4]!=detail[5]
        if pixels is None: pixels=detail[4:]
        assert pixels==detail[4:]
        parts.append(value(path,'PANEL'))
    print(version,medcols(parts))
print('Matched board and cell accessibility digests',pixels)
print('Matched game state',state)
panel=[]
for v in ('base','trial'):
    path=root/'pixels'/f'{v}.log'
    check(path)
    panel.append(value(path,'PANEL_PIXELS'))
assert panel[0]==panel[1] and panel[0][0]!=panel[0][1]
print('Original and candidate visible panel pixels matched before and after:',panel[0])
