from pathlib import Path
import json

p = Path(__file__).resolve().parent
for language in ['en','dual']:
    baseline = None
    for revision in ['base','baseparallel','coldparallel']:
        log = (p/f'{revision}-{language}.log').read_text().splitlines()
        assert 'Verified original manual slot bytes' in log
        assert not any(l.startswith(('ERROR:', 'SCRIPT ERROR:')) for l in log)
        loaded, = [l for l in log if l.startswith('LOADED ')]
        drawers = [json.loads(l[7:]) for l in log if l.startswith('DRAWER ')]
        assert len(drawers)==4
        state = [loaded,[[r[k] for k in ('line','focus','labels','pixels')] for r in drawers]]
        if baseline is None:
            baseline = state
        assert state==baseline,language
    print(language, baseline[0], 'Four drawer presentations and original slot verified.')
