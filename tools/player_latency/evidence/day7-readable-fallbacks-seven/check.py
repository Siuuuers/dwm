from pathlib import Path
import json,re
lines=Path('parity/result.log').read_text().splitlines()
assert not any(s.startswith(('ERROR','SCRIPT ERROR')) for s in lines)
fonts=[json.loads(s[5:]) for s in lines if s.startswith('FONT ')]
assert {f[0] for f in fonts}=={'jp','hc','kr','sc'} and all(n>1000 and len(h)==64 for _,h,n,_ in fonts)
expected={}
for line in Path('font-sources.txt').read_text().splitlines():
    digest,path=line.split()
    expected[Path(path).name.split('-')[3]]=digest
assert expected=={f[0]:f[1] for f in fonts}
print('Four readable imports matched source bytes, supported character sets and font families.')
s=Path('tests/typography.log').read_text()
assert 'All tests passed!' in s and 'SCRIPT ERROR' not in s
print('Candidate typography suite:',re.search(r'Passing Tests\s+(\d+)',s)[1],'tests and',re.search(r'Asserts\s+(\d+)',s)[1],'assertions passed')
