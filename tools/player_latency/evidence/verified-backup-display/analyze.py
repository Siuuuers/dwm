import json
from pathlib import Path
from statistics import median
from subprocess import check_call
import sys

for folder in (Path('.'), Path('project')):
    print('Combined drafts incremental comparison' if folder == Path('.') else 'Project baseline to proposed branch',flush=True)
    check_call([sys.executable, 'compare.py'], cwd=folder)

for name in ('baseline','trial'):
    profile = [json.loads(line.split(' ',1)[1]) for line in Path('trace',name+'.log').read_text().splitlines() if line.startswith('DWM_SAVE_LOAD_PROFILE ')]
    final_inspections = []
    for i in range(4):
        rows = [r for r in profile if r['scope']=='backup_inspection' and r['context']==f'f5-{i}' and r['locator']=='quick']
        assert rows and all(r['ok'] for r in rows)
        final_inspections.append(rows[-1])
    print(name,'last quick-slot inspection median us',median(r['elapsed_us'] for r in final_inspections),'parses',sum('parse_us' in r for r in final_inspections))
def verification(name):
    lines = Path('verify',name+'.log').read_text().splitlines()
    assert 'Verified original manual slot bytes' in lines
    docs = [line for line in lines if line.startswith('DOCUMENT ')]
    assert len(docs)==4
    assert [line for line in lines if line.startswith('REVISION ')] == ['REVISION invalid unavailable false','REVISION valid occupied true','REVISION restore occupied true']*4
    return docs
assert verification('baseline') == verification('trial')
print('All four quick-save documents matched after excluding saved_time. Replacement, corruption and restoration checks passed.')
