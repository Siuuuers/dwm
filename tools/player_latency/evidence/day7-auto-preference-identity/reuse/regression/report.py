from pathlib import Path
import re
p=Path(__file__).resolve().parent;results={}
for v in ('base','three'):
    sums={}; files=sorted(p.glob(v+'-*.log'));assert len(files)==6
    for f in files:
        s=f.read_text();assert 'All tests passed!' in s and 'SCRIPT ERROR' not in s,f
        n=int(re.search(r'^Tests\s+(\d+)',s,re.M)[1]);assert n==int(re.search(r'Passing Tests\s+(\d+)',s)[1]) and n>0 and int(re.search(r'Asserts\s+(\d+)',s)[1])>0
        sums[f.name.split('-',1)[1]]=n
    results[v]=sums;print(v,sum(sums.values()),'passed across',len(files),'suites')
base=results['base'];candidate=results['three']
for k,n in base.items():assert candidate[k]==n+(k=='test_profile_parse_reuse.log'),k
