import json
import re
from pathlib import Path
p=Path(__file__).resolve().parent
states=[]
for variant in ('base','three'):
    tests=(p/'linux'/f'tests-{variant}.log').read_text()
    for name,expected in [('Tests',32),('Passing Tests',32),('Asserts',3701)]:
        assert int(re.search(rf'^{name}\s+(\d+)\s*$',tests,re.M)[1])==expected
    assert 'All tests passed!' in tests and not re.search(r'^(ERROR|SCRIPT ERROR):',tests,re.M)
    lines=(p/'menus'/f'{variant}.log').read_text().splitlines()
    assert lines.count('ROUTE_DONE')==1
    assert not [x for x in lines if x.startswith(('ERROR:','SCRIPT ERROR:'))]
    sheets=[json.loads(x[5:]) for x in lines if x.startswith('MENU ')]
    assert [(s[0],len(s[1])) for s in sheets]==[('assignments',9),('rules',4)]
    assert all(s[2] and s[3] and all(row[0] and row[1] for row in s[1]) for s in sheets)
    states.append(sheets)
assert states[0]==states[1]
combined=(p/'compat/combined.log').read_text()
assert 'All tests passed!' in combined and not re.search(r'^(ERROR|SCRIPT ERROR):',combined,re.M)
assert re.search(r'^Passing Tests\s+33\s*$',combined,re.M)
assert re.search(r'^Asserts\s+3711\s*$',combined,re.M)
