from pathlib import Path
import re
root=Path(__file__).resolve().parent
blocks={}
trial=None
for line in (root/'windows-ci.txt').read_text(encoding='utf-8-sig').splitlines():
    marker=re.search(r'BOARD_TRIAL (\d+-(?:parent|base|draft))\s*$',line)
    if marker:
        trial=marker[1]
        blocks[trial]=[[],[]]
    result=re.search(r'((?:BOARD_TIME|PUBLIC_TIME|SLICE_TIMES) (?:beginner|intermediate|expert) .+)',line)
    if trial and result:
        text=result[1]
        blocks[trial][0 if text.startswith('BOARD_TIME ') else 1].append(text)
assert len(blocks)==12
for trial,(search,public) in blocks.items():
    assert len(search)==9 and len(public)==12, (trial,len(search),len(public))
    for prefix,lines in [('',search),('public-',public)]:
        (root/('windows-'+prefix+trial+'.log')).write_text('\n'.join(lines)+'\n')
