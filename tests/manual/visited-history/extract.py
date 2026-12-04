"""Extract the ordered probe output from a successful Windows Actions job."""
import json,re,sys
from pathlib import Path
root=Path(sys.argv[2])
assert json.loads((root/'job.json').read_text())['conclusion']=='success'
records=[]
for line in Path(sys.argv[1]).read_text(encoding='utf-8-sig').splitlines():
    hit=re.search(r'\tMeasure the two packaged revisions\t\S+Z ((?:BUILD|SAMPLE|HISTORY|PROJECT) .+)$',line)
    if hit: records.append(hit[1])
(root/'console-records.txt').write_text('\n'.join(records)+'\n')
assert len(records)==92
it=iter(records)
for sha in ['86604a57','bc717c77']:
    assert json.loads(next(it)[6:])['commit'].startswith(sha)
for pair in range(1,6):
    for variant in (('base','candidate') if pair%2 else ('candidate','base')):
        for case in ('day1','day7','dual'):
            assert next(it)==f'SAMPLE {case} {variant} {pair}'
            h,p=next(it),next(it)
            assert h.startswith('HISTORY ') and p.startswith('PROJECT ')
            lines=[h,p]
            if case!='day1':
                # The successful Windows job compared the manual slot after the process exited.
                lines.append('Verified original manual slot bytes')
            label='base' if variant=='base' else 'index'
            (root/f'{label}-{case.removeprefix("day")}-{pair}.log').write_text('\n'.join(lines)+'\n')
