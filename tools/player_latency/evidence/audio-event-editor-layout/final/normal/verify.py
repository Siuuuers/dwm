from pathlib import Path
import json,re
p=Path(__file__).resolve().parent
counts=[]
for variant in ['base','three']:
    text=(p/f'tests-{variant}.log').read_text()
    assert 'All tests passed!' in text and not re.search(r'^(ERROR|SCRIPT ERROR):',text,re.M)
    count=[int(re.search(rf'^{name}\s+(\d+)\s*$',text,re.M)[1]) for name in ('Tests','Passing Tests','Asserts')]
    assert count[0]==count[1]>0 and count[2]>=count[0]
    counts.append(count)
assert counts[0]==counts[1]
for order in [0,1]:
    state=[]
    for v in ['base','three']:
        lines=(p/f'{v}-{order}.log').read_text().splitlines()
        assert lines.count('ROUTE_DONE')==1 and not any(s.startswith(('ERROR:', 'SCRIPT ERROR:')) for s in lines)
        state.append([s for s in lines if s.startswith(('EVENTS ','CONTROLS ','FOCUS ','OUTCOME '))])
    assert len(state[0])==8 and state[0]==state[1]
print('Passing tests:',counts[0][0],'; assertions:',counts[0][2])
