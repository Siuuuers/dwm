import json
from pathlib import Path
from statistics import median

root = Path(__file__).parent
output = []
for variant in ('base', 'reuse'):
    samples = []
    for pair in range(1, 4):
        lines = (root / f'{variant}-{pair}.log').read_text().splitlines()
        def records(prefix):
            return [json.loads(line[len(prefix):]) for line in lines if line.startswith(prefix)]
        clicks, handler, pause = (records(prefix) for prefix in ('HISTORY ', 'PHASE ', 'PAUSE '))
        assert len(clicks) == len(handler) == len(pause) == 4 and 'Verified original manual slot bytes' in lines
        for trial, (click, stages, nested) in enumerate(zip(clicks, handler, pause)):
            assert click['trial'] == trial and click['rows'] == 94
            data = {k.removesuffix('_us'): v / 1000 for k, v in {**stages, **nested}.items()}
            data['pre_and_post_handler'] = click['dispatch_ms'] - sum(stages.values()) / 1000
            data['after_dispatch_to_draw'] = click['open_ms'] - click['dispatch_ms']
            samples.append((pair, trial, data))
    for name, first in [('first', True), ('repeat', False)]:
        data = {k: round(median(median(s[k] for p, t, s in samples if p == pair and (t == 0) == first)
                          for pair in range(1, 4)), 2) for k in samples[0][2]}
        output.append({'revision': variant, 'open': name, **data})
print(json.dumps(output, indent=2))
