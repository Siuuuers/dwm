"""Compare paired Gallery timings. Supply the directory with all three runs."""
import argparse
import csv
import json
from pathlib import Path
from statistics import median

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('directory', type=Path)
root = parser.parse_args().directory
fields = ['series','locale','action','base_median_ms','comparison_median_ms','paired_median_change_ms','paired_median_absolute_difference_ms','comparison_faster','pairs']
summary = []
for series, subdirectory in [('original','.'),('repeat','second-host'),('identical','identical')]:
    directory = root / subdirectory
    records = json.loads((directory/'windows-row.json').read_text())
    receipts = json.loads((directory/'windows-row-packages.json').read_text())
    fingerprints = {r['archive'] for r in receipts}
    assert len(receipts) == 2 and len(fingerprints) == (1 if series == 'identical' else 2)
    if series == 'original':
        initial = fingerprints
    else:
        assert fingerprints <= initial
    assert len(records) == 28
    for locale in ['en','ja']:
        selected = [r for r in records if r['locale'] == locale]
        assert len({r['profile'] for r in selected}) == 1
        for action in ['open','artwork','dialogue','back','reopen','cycles']:
            groups = []
            for build in ['base','draft']:
                samples = sorted((r for r in selected if r['build']==build),key=lambda r:r['pair'])
                assert [r['pair'] for r in samples] == list(range(7))
                groups.append([median(r['cycles']) if action=='cycles' else r[action] for r in samples[1:]])
            a,b = groups
            changes = [y-x for x,y in zip(a,b)]
            summary.append([series, locale, action, *[round(n,3) for n in (median(a),median(b),median(changes),median(map(abs,changes)))],sum(x<0 for x in changes),len(changes)])
with (root/'windows-host-comparison.csv').open('w',newline='') as f:
    writer=csv.writer(f)
    writer.writerow(fields)
    writer.writerows(summary)
