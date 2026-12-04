import csv
import re
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
samples = []
counts = []
for path in sorted(root.glob('[1-8]-*.log')):
    raw = path.read_text()
    trial, revision = path.stem.split('-')
    assert "All tests passed!" in raw, path
    counts.append(int(re.search(r'Asserts\s+(\d+)', raw)[1]))
    actions = re.findall(r'PANEL_TIME (\w+) (\d+) (\d+)', raw)
    assert [action for action, *_ in actions] == ['first_open', 'first_read', 'reply'], path
    for action, dispatch, presented in actions:
        samples.extend([(trial, revision, action, 'dispatch', int(dispatch)),
                        (trial, revision, action, 'first_post_draw', int(presented))])
    drawn, adopted, frames = map(int, re.search(r'REPLY_PHASE (\d+) (\d+) (\d+)', raw).groups())
    assert 0 < drawn <= adopted and frames >= 1
    samples.extend([(trial, revision, 'reply', 'pending_draw_callback', drawn),
                    (trial, revision, 'reply', 'adoption_observed', adopted)])
assert len(counts) == 8 and min(counts) > 0
with (root / 'samples.csv').open('w') as output:
    writer = csv.writer(output)
    writer.writerow(['trial', 'revision', 'action', 'phase', 'microseconds'])
    writer.writerows(samples)
with (root / 'medians.csv').open('w') as output:
    writer = csv.writer(output)
    writer.writerow(['action', 'phase', 'baseline_ms', 'draft_ms', 'baseline_over_draft'])
    for action, phase in dict.fromkeys((row[2], row[3]) for row in samples):
        values = []
        for revision in ('base', 'draft'):
            times = [t / 1000 for _, rev, a, p, t in samples if (rev, a, p) == (revision, action, phase)]
            assert len(times) == 4
            values.append(median(times))
        writer.writerow([action, phase, *(round(v, 3) for v in values), round(values[0] / values[1], 3)])
print(f'{len(counts)} runs, {sum(counts)} assertions')
