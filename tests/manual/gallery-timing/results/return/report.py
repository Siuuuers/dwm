import csv
import json
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
observations = json.loads((root / 'observations.json').read_text())
summary = []
for system in ('Linux', 'Windows'):
    for locale in ('en','ja'):
        group = [r for r in observations if (r['system'],r['locale']) == (system,locale)]
        count = 5 if system == 'Linux' else 7
        assert len(group) == 2*count
        for pair in range(1,count):
            assert len({r['record_sha'] for r in group if r['pair']==pair}) == 1
        assert {r['reopen_focus'].split('/')[-1] for r in group} == {'TitleReturn'}
        for row in group:
            returns = row['returns']
            assert len(returns) == 10 and all(0 < a <= b for a,b in returns)
            row['warm_dispatch'] = median(a for a,b in returns)
            row['warm_frame'] = median(b for a,b in returns)
        for metric in ('first_dispatch','back','warm_dispatch','warm_frame'):
            groups = []
            for build in ('base','draft'):
                rows = sorted((r for r in group if r['build']==build),key=lambda r:r['pair'])
                assert [r['pair'] for r in rows] == list(range(count))
                groups.append([r[metric] for r in rows[1:]])
            before, after = groups
            diff = [y-x for x,y in zip(before,after)]
            summary.append([system,locale,metric,round(median(before),3),round(median(after),3),round(median(diff),3),sum(d<0 for d in diff),len(diff)])
with (root/'summary.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['system','locale','measure','baseline_ms','draft_ms','median_paired_change_ms','draft_faster','pairs'])
    w.writerows(summary)
