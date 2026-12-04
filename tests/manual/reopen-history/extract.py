import re,sys,json
from pathlib import Path
root=Path(sys.argv[2])
records=[]
for line in Path(sys.argv[1]).read_text(encoding='utf-8-sig').splitlines():
    hit=re.search(r'\tMeasure the two packaged revisions\t\S+Z ((?:BUILD|SAMPLE|HISTORY) .+)$',line)
    if hit:records.append(hit[1])
(root/'console-records.txt').write_text('\n'.join(records)+'\n')
it=iter(records)
assert len(records)==152
for sha in ('86604a57','e2027170'):
    assert json.loads(next(it)[6:])['commit'].startswith(sha)
for pair in range(1,6):
    for variant in (('base','candidate') if pair%2 else ('candidate','base')):
        for case in ('day1','day7','dual'):
            assert next(it)==f'SAMPLE {case} {variant} {pair}'
            lines=[next(it) for _ in range(4)]
            assert [json.loads(r[8:])['trial'] for r in lines]==[0,1,2,3]
            if case!='day1':lines.append('Verified original manual slot bytes')
            version='base' if variant=='base' else 'reuse'
            (root/f'{version}-{case}-{pair}.log').write_text('\n'.join(lines)+'\n')
