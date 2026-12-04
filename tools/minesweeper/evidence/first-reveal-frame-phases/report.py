import json
from pathlib import Path
from statistics import median
root = Path(__file__).resolve().parent
variants = ['base', 'rng', 'cells', 'combined']
reference = None
pixels = None
def record(path, marker):
    matches = [line[len(marker)+1:] for line in path.read_text().splitlines() if line.startswith(marker+' ')]
    assert len(matches) == 1, (path,marker)
    return json.loads(matches[0])
def checked(path):
    global reference
    data = record(path, 'FIRST_DRAW')
    times = [data.pop(key) for key in ['dispatch','draw']]
    if reference is None:
        reference = data
    assert data == reference and 'RETURNED line.Day1.011' in path.read_text()
    assert ('Verified original manual slot bytes' in path.read_text() or 'VERIFIED_REVEAL ' in path.read_text())
    return times
def ms(values):
    return ' '.join(f'{median(series)/1000:.2f}' for series in zip(*values))
for platform, folder, phases in [('Linux',root,3), ('Windows',root/'windows',2)]:
    draws = {}
    print(platform,'median ms: dispatch, input to drawn frame; paired wins vs original')
    for v in variants:
        values = [checked(folder/'action'/f'{v}-{i}.log') for i in range(1,5)]
        draws[v] = [r[1] for r in values]
        print(v, ms(values), sum(x<y for x,y in zip(draws[v],draws['base'])), '/4')
    print('Frame profile ms: dispatch, dispatch end to pre-draw, pre- to post-draw, overall; cell count')
    for v in variants:
        p = []
        for i in range(1,phases+1):
            path = folder/'profile'/f'{v}-{i}.log'
            checked(path)
            row = record(path,'PHASE')
            assert row[4:] == [1 if v in ('combined','cells') else 64,64]
            p.append(row[:4])
        print(v, ms(p),row[4:])
print('Linux detail ms: owner dispatch, presentation update, accumulated cell drawing; idle frame interval')
for v in variants:
    vals = []
    for i in range(1,3):
        path = root/'detail'/f'{v}-{i}.log'
        checked(path)
        row = record(path,'DETAIL')
        assert row[4] != row[5] and row[2] == (1 if v in ('cells','combined') else 64)
        if pixels is None:
            pixels = row[4:]
        assert row[4:] == pixels
        vals.append([row[0],row[1],row[3],median(record(path,'IDLE'))])
    print(v,ms(vals))
print('Matched board pixels before and after and all cell accessibility names/descriptions:', pixels)
print('Matched game state:', reference)
