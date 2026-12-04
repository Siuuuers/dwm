from pathlib import Path
import json
from statistics import median
root = Path(__file__).resolve().parent
reference = None
metrics = {}
for mode in ('timing','trace'):
    print(mode)
    for variant in ('base','draft'):
        samples = []
        for path in sorted((root/mode).glob(f'{variant}-*.log')):
            log = path.read_text()
            assert 'Verified original manual slot bytes' in log and 'RETURNED' in log, path
            rows = [json.loads(s[5:]) for s in log.splitlines() if s.startswith('FLAG ')]
            assert [r[0] for r in rows] == list(range(8)), path
            outcomes = [r[5:] for r in rows]
            if reference is None:
                reference = outcomes
            assert reference == outcomes, path
            if mode == 'trace':
                counts = [json.loads(s[11:]) for s in log.splitlines() if s.startswith('DRAW_COUNT ')]
                assert len(counts)==8 and all(n==484 for _,_,n in counts)
                print(variant, 'cell draw callbacks, ordered presses', [n for _,n,_ in counts])
            else:
                samples.append([median([r[i]/1000 for r in rows if r[0] in indexes]) for indexes in ([2,4,6],[3,5,7]) for i in (1,4)])
                print(path.name, 'repeat flag dispatch/frame, repeat unflag dispatch/frame ms', [round(v,2) for v in samples[-1]])
        if mode == 'timing':
            assert len(samples)==3
            metrics[variant] = samples
            print(variant, 'median of process medians', [round(median(col),2) for col in zip(*samples)])
print('All eight moves matched across timings and traces in command, cell mark, accessibility name, mine estimate, board hash, revision and grid focus.')
pixels = []
for variant in ('base','draft'):
    log = (root/'pixels'/f'{variant}-1.log').read_text()
    assert 'Verified original manual slot bytes' in log
    rows = [json.loads(s[7:]) for s in log.splitlines() if s.startswith('PIXELS ')]
    assert len(rows) == 8 and all(len(r) == 2 and len(r[1]) == 64 for r in rows)
    pixels.append(rows)
assert pixels[0] == pixels[1]
print('The visible panel matched pixel-for-pixel after each of the eight presses.', pixels[0][0][0])
