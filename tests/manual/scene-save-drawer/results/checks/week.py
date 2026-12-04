from pathlib import Path
import csv,json,re
from collections import Counter
baseline=Path(__file__).with_name('baseline-actions.csv')
ref=[(r['action'],r['detail']) for r in csv.DictReader(baseline.open())]
log=Path(__file__).with_name('full-week.log').read_text()
rows=[json.loads(line.partition('PLAYER_LATENCY ')[2]) for line in log.splitlines() if 'PLAYER_LATENCY {' in line]
observed=[(r['action'],r['detail']) for r in rows]
assert observed==ref, (len(observed),len(ref),next(((x,y) for x,y in zip(observed,ref) if x!=y),None))
assert 'All tests passed!' in log
proof={'matched_ordered_actions':len(ref),'actions':dict(Counter(a for a,d in ref)),'assertions':int(re.search(r'Asserts\s+(\d+)',log)[1])}
print(json.dumps(proof,indent=2))
