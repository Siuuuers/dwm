from pathlib import Path
import json
expected=json.loads(Path('embedded-sha256.json').read_text())
lines=Path('font-parity.log').read_text().splitlines()
assert not any(line.startswith(('ERROR','SCRIPT ERROR')) for line in lines)
results=[json.loads(line[5:]) for line in lines if line.startswith('FONT ')]
assert len(results)==len(expected)==4 and {r[0]:r[3] for r in results}==expected
for tag,name,count,digest in results:
    assert count>10000 and name
    print(tag,'same font bytes and supported character set',count)

import re
suite=Path('tests/typography.log').read_text()
assert 'All tests passed!' in suite and 'SCRIPT ERROR' not in suite
print('Candidate typography suite:',re.search(r'Passing Tests\s+(\d+)',suite)[1],'tests and',re.search(r'Asserts\s+(\d+)',suite)[1],'assertions')
