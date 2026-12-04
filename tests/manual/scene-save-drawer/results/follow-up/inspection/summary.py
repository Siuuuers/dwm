from pathlib import Path
from statistics import median
import json
root=Path(__file__).resolve().parent
for route in ('single','full'):
    ms=[]
    for pair in range(1,4):
        s=(root/f'{route}-{pair}.log').read_text()
        rows=[json.loads(l[8:]) for l in s.splitlines() if l.startswith('INSPECT ')]
        assert len(rows)==12 and all(len(r)==9 for r in rows)
        ms.append(median(sum(r.values()) for r in rows)/1000)
    s=(root/f'phases-{route}.log').read_text().split('DRAWER {')[-1]
    phases=[json.loads(l.split(' ',1)[1]) for l in s.splitlines() if l.startswith('DWM_SAVE_LOAD_PROFILE ')]
    parsers=[r for r in phases if r['scope']=='document_parse']
    occupied=[r for r in phases if r['scope']=='backup_inspection' and 'parse_us' in r]
    assert len(parsers)==len(occupied)==12*(1 if route=='single' else 7)
    print(route, 'all nine inspections, median ms',median(ms),'strict JSON cache hits',sum(r['cache_hit'] for r in parsers),'of',len(parsers),'occupied median read/parse phase us',median(r['revision_read_us'] for r in occupied),median(r['parse_us'] for r in occupied))
