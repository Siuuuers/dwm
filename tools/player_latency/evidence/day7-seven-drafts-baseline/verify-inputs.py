from pathlib import Path
import json
import subprocess
import sys

repo=sys.argv[1]
def blob(rev,path):
    return subprocess.check_output(['git','-C',repo,'show',rev+':'+path])
revisions=json.loads(Path('revisions.json').read_text())
baseline=revisions['defaultBranchRef']['target']['oid']
assert baseline.startswith('86604a57')
owners={'text':739,'caption':745,'rail':746,'layout':747,'profile':697,'decoder':696}
for entry in Path('paths.txt').read_text().splitlines():
    key,path=entry.split()
    head=revisions['p'+str(owners[key])]['headRefOid']
    assert Path('src',key+'-base.txt').read_bytes()==blob(baseline,path)
    assert Path('src',key+'-three.txt').read_bytes()==blob(head,path)
head=revisions['p676']['headRefOid']
assert Path('typography.original').read_bytes()==blob(baseline,'scripts/ui/UiTypography.gd')
assert Path('typography.candidate').read_bytes()==blob(head,'scripts/ui/UiTypography.gd')
font=blob(head,'assets/ui/gallery/fonts/fusion-pixel-10px-proportional-latin.res')
bundle_head=Path('windows/head.sha').read_text().strip()
assert font==blob(bundle_head,'tools/player_latency/shop-card-browse/font.bin')
print('Confirmed all six script/style pairs, font mapping and candidate font against the recorded Git revisions.')
