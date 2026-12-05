from pathlib import Path
import re
files=sorted(Path(__file__).resolve().parent.glob('test_*.log'))
assert len(files)==9
total=0
for f in files:
    s=f.read_text()
    assert 'All tests passed!' in s and 'SCRIPT ERROR' not in s,f
    tests,=re.findall(r'^Tests\s+(\d+)',s,re.M)
    passed,=re.findall(r'Passing Tests\s+(\d+)',s)
    assert passed==tests and int(tests)>0
    total+=int(tests)
print(total,'tests passed in',len(files),'suites with drafts #739, #745 and #746')
