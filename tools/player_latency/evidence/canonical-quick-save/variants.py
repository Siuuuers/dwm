from pathlib import Path
from statistics import median
from subprocess import check_call
import json
import sys
for label,d in [('full string scan','paired'),('field-name scan','field-paired'),('anchored scan','prefix-paired')]:
    print(label, 'eight interleaved pairs per catalog and retained capture', flush=True)
    check_call([sys.executable,'report.py'],cwd=d)
print('Field-name scan on the PR candidate, with shared character range',flush=True)
check_call([sys.executable,'compare.py'],cwd='names/exact')
for version in ('baseline','trial'):
    medians=[]
    for pair in (1,2,3):
        lines=Path('names','condition',f'{version}-{pair}.log').read_text().splitlines()
        sessions=[json.loads(l[10:]) for l in lines if l.startswith('CONDITION ')]
        assert len(sessions)==4
        medians.append(median(t for s in sessions for t in s))
    print(version,'median of launch medians for guard us',median(medians))
for i in (1,2,3):
    versions=[]
    for version in ('baseline','trial'):
        lines=Path('names','exact',f'{version}-{i}.log').read_text().splitlines()
        versions.append([l for l in lines if l.startswith('DOCUMENT ')])
    assert len(versions[0])==4 and versions[0]==versions[1]
check_call([sys.executable,'summarize.py'],cwd='names/windows')
import re
suites=list(Path('names').glob('test_*.log'))
assert len(suites)==7
tests=asserts=0
for p in suites:
    t=p.read_text();assert 'All tests passed' in t
    tests+=int(re.search(r'Passing Tests\s+(\d+)',t).group(1))
    asserts+=int(re.search(r'Asserts\s+(\d+)',t).group(1))
print(tests,'tests and',asserts,'assertions passed')
from collections import defaultdict
measures=defaultdict(dict)
for version in ('baseline','trial'):
    for launch in (1,2,3):
        path=Path('switching')/f'{version}-{launch}.log'
        txt=path.read_text()
        assert 'All tests passed' in txt and re.search(r'Asserts\s+39\b',txt)
        times=[l.split() for l in txt.splitlines() if l.startswith('LOCALE_TIME ')]
        assert len(times)==5
        for _,locale,commit,draw in times:
            measures[locale][version,launch]=[int(commit)/1000,int(draw)/1000]
for locale,results in measures.items():
    print(locale,'switch commit and draw, baseline then trial',[[round(median(results[v,i][j] for i in (1,2,3)),2) for j in range(2)] for v in ('baseline','trial')])
print('Bilingual Day 7 F5 against project baseline, complement scan',flush=True)
check_call([sys.executable,'compare.py'],cwd='bilingual')
for i in (1,2,3):
    docs=[[l for l in (Path('bilingual')/f'{v}-{i}.log').read_text().splitlines() if l.startswith('DOCUMENT ')] for v in ('baseline','trial')]
    assert len(docs[0])==4 and docs[0]==docs[1]
