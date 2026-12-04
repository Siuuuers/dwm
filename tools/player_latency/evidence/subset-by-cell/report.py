import json, csv, statistics, re
from pathlib import Path
from collections import defaultdict
root = Path(__file__).resolve().parent
samples = defaultdict(list)
checks = defaultdict(set)
for f in sorted(root.glob('*.log')):
    trial = re.fullmatch(r'(public-|ordinary-|windows-)?(\d+)-(parent|draft|base)', f.stem)
    if not trial:
        continue
    suite, _, revision = trial.groups()
    totals = defaultdict(int)
    for line in f.read_text().splitlines():
        if line.startswith('BOARD_TIME '):
            _, level, seed, timing, result = line.split(' ', 4)
            checks['search', level, seed].add(json.dumps(json.loads(result),sort_keys=True))
            totals[level] += int(timing)
        if line.startswith('PUBLIC_TIME '):
            _, level, start, timing, slices, digest = line.split()
            checks['selected', level, start].add((slices, digest))
            samples['linux', 'generator' if suite=='ordinary-' else 'selected', level, start, revision].append(int(timing)/1000)
        if line.startswith('SLICE_TIMES '):
            _, level, start, times = line.split(' ',3)
            samples['linux', 'longest slice', level, start, revision].append(max(json.loads(times))/1000)
    for level, us in totals.items():
        samples['windows' if suite=='windows-' else 'linux','three seeds',level,'all',revision].append(us/1000)
assert all(len(values)==1 for values in checks.values())
with (root/'medians.csv').open('w') as f:
    writer=csv.writer(f)
    writer.writerow(['platform','workload','difficulty','start','original_ms','pr714_ms','candidate_ms','runs_original_parent_candidate'])
    for key in sorted(set(k[:-1] for k in samples)):
        sets=[samples[(*key,r)] for r in ('base','parent','draft')]
        writer.writerow([*key,*[round(statistics.median(v),3) if v else '' for v in sets],'/'.join(str(len(v)) for v in sets)])
