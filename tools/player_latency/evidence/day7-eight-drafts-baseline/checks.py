from pathlib import Path
import re
files=sorted(Path('tests').glob('test_*.log'))
assert len(files)==8
total=assertions=0
for p in files:
    text=p.read_text()
    assert 'All tests passed!' in text and 'SCRIPT ERROR' not in text,p
    count=int(re.search(r'Passing Tests\s+(\d+)',text)[1])
    checks=int(re.search(r'Asserts\s+(\d+)',text)[1])
    assert count and checks
    print(p.stem,count,checks)
    total+=count;assertions+=checks
print('Combined candidate:',total,'tests and',assertions,'assertions passed')
