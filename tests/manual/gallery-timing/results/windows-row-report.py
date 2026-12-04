import csv
import json
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
rows = json.loads((root / 'windows-row.json').read_text())
packages = json.loads((root / 'windows-row-packages.json').read_text())
assert len(packages) == 2 and len({p['executable'] for p in packages}) == 1
assert len(rows) == 28
summary = []
for locale, expected in [('en', 'Return'), ('ja', '戻る')]:
    selected = [r for r in rows if r['locale'] == locale]
    assert {r['focus'] for r in selected} == {expected}
    assert len({r['profile'] for r in selected}) == 1
    assert all(len(r['cycles']) == 6 and min(r['cycles']) > 0 for r in selected)
    for metric in ['open', 'artwork', 'dialogue', 'back', 'reopen', 'cycles']:
        paired = []
        for build in ['base','draft']:
            samples = sorted((r for r in selected if r['build'] == build), key=lambda r:r['pair'])
            assert [r['pair'] for r in samples] == list(range(7))
            paired.append([median(r[metric]) if metric=='cycles' else r[metric] for r in samples[1:]])
        base, draft = paired
        differences = [b-a for a,b in zip(base,draft)]
        summary.append([locale,metric,round(median(base),3),round(median(draft),3),round(median(differences),3),sum(v<0 for v in differences),len(base)])
with (root/'windows-row-summary.csv').open('w') as stream:
    writer = csv.writer(stream)
    writer.writerow(['locale','metric','baseline_ms','candidate_ms','paired_change_ms','candidate_faster','pairs'])
    writer.writerows(summary)
