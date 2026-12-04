import json,re
from pathlib import Path
folder=Path(__file__).parent
lines=(folder/'access-console.log').read_text().splitlines()
rows=[json.loads(m[1]) for l in lines if (m:=re.search(r'\S+Z ACCESS (\{.*\})',l))]
assert len(rows)==16
for locale in ('en','dual'):
    seen={}
    for version in ('base','draft'):
        for trial in range(4):
            matches=[r for r in rows if (r['locale'],r['version'],r['trial'])==(locale,version,trial)]
            assert len(matches)==1
            r=matches[0];pos='bottom' if trial%2 else 'top'
            assert r['position']==pos and r['count']==len(r['rows'])>0 and r['close']==1
            assert r['expected'] and r['expected']==r['rows'] and set(r['rows'])<=set(r['all_text_matches'])
            assert seen.setdefault(pos,r['rows'])==r['rows']
    assert seen['top']!=seen['bottom']
    print(locale, *(f"{pos} {len(names)}" for pos,names in seen.items()))
(folder/'native-checks.jsonl').write_text(''.join(json.dumps(r)+'\n' for r in rows))
