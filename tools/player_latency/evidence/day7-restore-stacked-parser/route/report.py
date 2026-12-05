from pathlib import Path
import json,statistics
p=Path(__file__).resolve().parent
elapsed={'base':[],'three':[]}
identity=None
for i in range(1,9):
    for variant in elapsed:
        lines=(p/'linux'/f'{variant}-{i}.log').read_text().splitlines()
        assert 'Verified original manual slot bytes' in lines and 'ROUTE_DONE' in lines
        assert not any(l.startswith('SCRIPT ERROR') for l in lines)
        def items(tag):return [json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
        restored,=items('RESTORE')
        assert restored[0]=='line.Day7.untouched.impulse.004'
        toggles=items('AUTO_CLICK')
        assert len(toggles)==8 and all(t[1]==t[2]==(t[0]%2==0) and t[3]==restored[0] for t in toggles)
        current=[restored[0],restored[2],items('LAYOUT'),items('SPEECH_STATUS'),[t[:5] for t in toggles]]
        if identity is None:identity=current
        assert current==identity
        elapsed[variant].append(restored[1])
deltas=[a-b for a,b in zip(*elapsed.values())]
print('Linux production sources, click to first drawn caption, baseline/candidate/paired saving ms',
      *[round(statistics.median(v)/1000,3) for v in [*elapsed.values(),deltas]],'faster',sum(d>0 for d in deltas),'of',len(deltas))
