from pathlib import Path
from statistics import median
import json,sys
platform = sys.argv[1]
assert platform in ("linux","windows")
root = Path(__file__).resolve().parent/platform
def read(path, label):
    return [json.loads(s.split(' ',1)[1]) for s in path.read_text().splitlines() if s.startswith(label+' ')]
linux = root.parent/'timing/base-1.log'
reference = [r[5:] for r in read(linux, 'FLAG')]
assert len(reference) == 8
tier = read(linux,'TIER')
def reveal(path):
    record, = read(path, 'FIRST_DRAW')
    return (record.pop('dispatch')/1000, record.pop('draw')/1000), record
_, initial = reveal(linux)
blocks_by_variant = {}
for variant in ('base', 'cells', 'state', 'both'):
    blocks = []
    for i in range(1,5):
        path = root/f'expert-{variant}-{i}.log'
        first, outcome = reveal(path)
        assert outcome == initial, path
        rows = read(path, 'FLAG')
        assert tier == read(path,'TIER') and [r[5:] for r in rows] == reference
        assert [r[0] for r in rows] == list(range(8))
        assert 'RETURNED line.Day1.011' in path.read_text() and ('VERIFIED_REVEAL ' if platform == 'windows' else 'Verified original manual slot bytes') in path.read_text()
        blocks.append([median([r[col]/1000 for r in rows if r[0] in indices]) for indices in ([2,4,6],[3,5,7]) for col in (1,4)] + list(first))
        print(path.name, [round(x,2) for x in blocks[-1]])
    blocks_by_variant[variant]=blocks
    print(variant, 'median repeat flag dispatch/frame, repeat unflag dispatch/frame, first reveal dispatch/frame ms', [round(median(col),2) for col in zip(*blocks)])
for v in ('cells','state','both'):
    print(v, 'of four block medians faster than baseline (same column order)', [sum(a[c]<b[c] for a,b in zip(blocks_by_variant[v],blocks_by_variant['base'])) for c in range(6)])
print(platform, '128 flag/unflag outcomes matched the corresponding Linux baseline outcomes.')
