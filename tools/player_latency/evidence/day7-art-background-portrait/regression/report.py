from pathlib import Path
import re
p=Path(__file__).resolve().parent
sets=[]
for v in ['base','three']:
    sums=0;suites={}
    for f in sorted(p.glob(v+'-*.log')):
        s=f.read_text()
        assert 'All tests passed!' in s and 'SCRIPT ERROR' not in s,f
        n=int(re.search(r'^Tests\s+(\d+)',s,re.M)[1])
        a=int(re.search(r'Asserts\s+(\d+)',s)[1])
        assert n==int(re.search(r'Passing Tests\s+(\d+)',s)[1]) and n>0 and a>0
        suites[f.name.split('-',1)[1]]=(n,a);sums+=n
    assert len(suites)==4
    print(v,sums,'tests across',len(suites),'suites')
    sets.append(suites)
assert sets[0]==sets[1]
