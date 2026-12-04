from pathlib import Path
from statistics import median
import json

root=Path(__file__).resolve().parent
for env in ['linux','windows']:
    path=root if env=='linux' and not (root/'linux').is_dir() else root/env
    print(f'\n{env}')
    for r in json.loads((path/'results.json').read_text()):
        if r['metric']=='open_ms':
            print(r['route'],r['opening'],f"{r['base']:.2f} to {r['draft']:.2f} ms, faster in {r['wins']}/6 pairs")
    for r in json.loads((path/'lookup.json').read_text()):
        print(r['route'],f"list {r['base_ms']:.2f} to {r['candidate_ms']:.2f} ms, {r['speedup']:.2f}x in {r['faster_pairs']}/6")
print('\nAllocator-visible bytes released when clearing the display information and full parse cache')
memory=[]
for size in ['small','padded']:
    for v in ['base','draft']:
        samples=[]
        for n in range(1,4):
            log=(root/f'memory/{v}-{size}-{n}.log').read_text()
            assert 'Verified original manual slot bytes' in log
            r,=[json.loads(l[10:]) for l in log.splitlines() if l.startswith('RESIDENCY ')]
            assert r['display_entries']==(7 if v=='draft' else 0) and r['entries']==2
            samples.append(r)
        fields={k:median(row[k] for row in samples) for k in samples[0]}
        print(size,v,fields)
        memory.append(dict(size=size,version=v,samples=samples,median=fields))
(root/'memory/summary.json').write_text(json.dumps(memory,indent=2)+'\n')
