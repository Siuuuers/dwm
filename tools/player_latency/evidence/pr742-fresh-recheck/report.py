import csv
import itertools
import json
import random
import statistics
from pathlib import Path

root = Path(__file__).resolve().parent

def load_trial(path):
    lines = path.read_text().splitlines()
    assert not any(x.startswith(('ERROR:', 'SCRIPT ERROR:')) for x in lines), path
    assert 'RUNTIME_AT_CLICK false' in lines, path
    def records(tag):
        return [json.loads(x[len(tag)+1:]) for x in lines if x.startswith(tag+' ')]
    (startup,) = records('OPEN_US')
    states = [records(key) for key in ('OUTCOME','APP','LAUNCHER')]
    assert len(states[0]) == 1 and len(states[1]) == 3 and len(states[2][0][0]) == 6
    metrics = {'new_account_to_caption':startup / 1000}
    for name, dispatch, draw in records('TIMING'):
        assert 0 <= dispatch <= draw
        metrics[name+'_draw'] = draw / 1000
    assert len(metrics) == 11
    return metrics, states

def write(name, fields, rows):
    with (root/name).open('w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(fields)
        writer.writerows(rows)

_, reference = load_trial(root/'reference.log')
samples = []
data = {}
for row in (root/'order.tsv').read_text().splitlines():
    pair, variant = row.split()
    metrics, states = load_trial(root/'linux'/f'{variant}-{pair}.log')
    assert states == reference
    data[int(pair),variant] = metrics
    samples.extend([int(pair),variant,k,v] for k,v in metrics.items())
assert len(data) == 24
write('samples.csv',['pair','variant','metric','ms'],samples)

rng = random.Random(742)
summary = []
for metric in data[1,'base']:
    before = [data[i,'base'][metric] for i in range(1,13)]
    after = [data[i,'trace'][metric] for i in range(1,13)]
    diffs = [b-a for a,b in zip(before, after)]
    median = statistics.median
    boot = sorted(median(rng.choices(diffs,k=len(diffs))) for _ in range(20000))
    summary.append([metric,median(before),median(after),median(diffs),boot[499],boot[19499],sum(d>0 for d in diffs)])
write('summary.csv',['metric','baseline_median_ms','draft_median_ms','paired_difference_median_ms',
                     'bootstrap_95_low_ms','bootstrap_95_high_ms','slower_pairs_of_12'],summary)
for row in summary:
    print(row[0],*(round(x,1) for x in row[1:]))
