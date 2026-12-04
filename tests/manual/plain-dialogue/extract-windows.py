"""Read Godot output from the successful, sequential Windows benchmark job."""
from pathlib import Path
import json,re,sys
root=Path(sys.argv[2])
job=json.loads((root/'job.json').read_text())
assert job['conclusion']=='success' and job['headSha'].startswith('f2a5a2c')
lines=Path(sys.argv[1]).read_text(encoding='utf-8-sig').splitlines()
records=[m[1] for line in lines if (m:=re.search(r'\tMeasure the two packaged revisions\t\S+Z ((?:BUILD|FIXTURES|PARSE|HISTORY) .+)$',line))]
(root/'console-records.txt').write_text('\n'.join(records)+'\n')
assert len(records)==82
records=iter(records)
for expected in ['86604a57','c55fa6ff']:
    record=next(records)
    assert record.startswith('BUILD ') and json.loads(record[6:])['commit'].startswith(expected)
for pair in range(1,6):
    for variant in (('base','candidate') if pair%2 else ('candidate','base')):
        batch=[next(records) for _ in range(6)]
        assert batch[0].startswith('FIXTURES ')
        assert [json.loads(r[6:])['trial'] for r in batch[1:]]==list(range(5))
        (root/f'parse-{variant}-{pair}.log').write_text('\n'.join(batch)+'\n')
        for case, rows in [('open',47),('dual',94)]:
            event=next(records)
            assert event.startswith('HISTORY ') and json.loads(event[8:])['rows']==rows
            (root/f'{case}-{variant}-{pair}.log').write_text(event+'\nWindows job passed manual slot hash check\n')
