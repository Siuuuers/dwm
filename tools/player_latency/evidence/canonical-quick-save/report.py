from pathlib import Path
from statistics import median
import json
from subprocess import check_call
import sys
def rows(file,tag):
    return [json.loads(l[len(tag):]) for l in file.read_text().splitlines() if l.startswith(tag)]
for path in (Path('.'),Path('ascii')):
    print('Candidate',str(path),flush=True)
    check_call([sys.executable,'compare.py'],cwd=path/'exact')
    for variant in ('baseline','trial'):
        ms=[]
        for pair in (1,2,3):
            samples=rows(path/'condition'/f'{variant}-{pair}.log','CONDITION ')
            assert len(samples)==4 and all(len(s)==16 for s in samples)
            ms.append(median(v for s in samples for v in s)/1000)
        print(variant,'unchanged condition per-launch ms',[round(n,3) for n in ms])
digests={}
for v in ('baseline','memo','identifier'):
    cases={}
    for pair in (1,2,3):
        for name,iters,us,digest in rows(Path('scalar')/f'{v}-{pair}.log','ENCODE '):
            assert digests.setdefault(name,digest)==digest
            cases.setdefault(name,[]).append(us/iters)
    print(v,'canonical hash us',{k:round(median(vv),2) for k,vv in cases.items()})
print('Disallowed-character scan',flush=True)
check_call([sys.executable,'compare.py'],cwd='scan/exact')
for variant in ('baseline','trial'):
    medians=[]
    for pair in (1,2,3):
        lines=rows(Path('scan/condition')/f'{variant}-{pair}.log','CONDITION ')
        assert len(lines)==4 and all(len(s)==16 for s in lines)
        medians.append(median(n for line in lines for n in line)/1000)
    print(variant,'rechecked condition ms',[round(v,3) for v in medians])
for folder in ('ascii','scan'):
    for pair in (1,2,3):
        def documents(version):
            lines=(Path(folder)/'exact'/f'{version}-{pair}.log').read_text().splitlines()
            return [l.split()[1] for l in lines if l.startswith('DOCUMENT ')]
        assert len(documents('baseline'))==4 and documents('baseline')==documents('trial')
print('Corresponding normalized saved documents matched in every measured ASCII and character-scan pair.')
for folder,versions in [('scan',['baseline','keys','disallowed']),('locales',['baseline','identifier','disallowed'])]:
    digests={}
    for variant in versions:
        cases={}
        for pair in (1,2,3):
            for key,iters,us,digest in rows(Path(folder)/f'{variant}-{pair}.log','ENCODE '):
                assert digests.setdefault(key,digest)==digest
                cases.setdefault(key,[]).append(us/iters)
        print(folder,variant,'median us/hash',{k:round(median(a),2) for k,a in cases.items()})
for v in ('baseline','trial'):
    probes=rows(Path('trace')/(v+'.log'),'GUARD ')
    collapsed=[]
    for i in range(4):
        group=[r for r in probes if r[0]==f'f5-{i}']
        assert group
        collapsed.append([len(group),*[sum(r[j] for r in group)/1000 for j in range(1,7)]])
    print('F5 per action',v,'checks, journal, capture, target, capture digest, envelope digest and total ms',[round(median(c),3) for c in zip(*collapsed)])
for folder in ['windows','scan/windows']:
    print(folder, 'occupied slot count and action, baseline and candidate ms',flush=True)
    check_call([sys.executable,'summarize.py'],cwd=folder)
import re
suites=list(Path('scan').glob('test_*.log'))
assert len(suites)==7
total_tests=total_asserts=0
for suite in suites:
    log=suite.read_text()
    assert 'All tests passed' in log
    total_tests+=int(re.search(r'Passing Tests\s+(\d+)',log).group(1))
    total_asserts+=int(re.search(r'Asserts\s+(\d+)',log).group(1))
print('Candidate focused suites',len(suites),'passing tests',total_tests,'assertions',total_asserts)
