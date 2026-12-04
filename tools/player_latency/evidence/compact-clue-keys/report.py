import csv
import json
import statistics
from collections import defaultdict
from pathlib import Path

root = Path(__file__).resolve().parent
observed = defaultdict(set)
samples = defaultdict(lambda: defaultdict(list))
rows = []
for platform, launches in [
    ('linux', '1-parent 2-draft 3-base 4-base 5-draft 6-parent 7-draft 8-parent 9-base 10-base 11-parent 12-draft'),
    ('windows', '1-base 2-parent 3-draft 4-draft 5-base 6-parent 7-parent 8-draft 9-base 10-base 11-draft 12-parent'),
]:
    for launch in launches.split():
        revision = launch.split('-')[1]
        prefix = 'windows-' if platform == 'windows' else ''
        sources = [('three seeds',''), ('selected','public-')]
        if platform == 'linux':
            sources.append(('generator','ordinary-'))
        for mode, middle in sources:
            lines = (root / (prefix+middle+launch+'.log')).read_text().splitlines()
            totals = defaultdict(list)
            public = set()
            peaks = set()
            for line in lines:
                if line.startswith('BOARD_TIME '):
                    _, level, seed, time, payload = line.split(' ',4)
                    observed['search',level,seed].add(json.dumps(json.loads(payload),sort_keys=True))
                    totals[level].append((seed,int(time)))
                elif line.startswith('PUBLIC_TIME '):
                    _, level, start, elapsed, slices, digest = line.split()
                    public.add((level,start))
                    observed[mode,level,start].add((slices,digest))
                    rows.append((platform,mode,level,start,revision,launch,int(elapsed)/1000))
                elif line.startswith('SLICE_TIMES '):
                    _, level, start, values = line.split(' ',3)
                    peaks.add((level,start))
                    rows.append((platform,'longest slice',level,start,revision,launch,max(json.loads(values))/1000))
            if mode == 'three seeds':
                assert len(totals) == 3 and all(sorted(seed for seed,_ in v)==['0','1','2'] for v in totals.values())
                for level,runs in totals.items():
                    rows.append((platform,mode,level,'all',revision,launch,sum(t for _,t in runs)/1000))
            else:
                assert len(public)==6
                if mode=='selected': assert peaks==public

assert all(len(results)==1 for results in observed.values()), {key: values for key,values in observed.items() if len(values)!=1}
with (root/'samples.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['platform','workload','difficulty','start','revision','launch','ms'])
    for platform,mode,level,start,rev,launch,ms in rows:
        w.writerow([platform,mode,level,start,rev,launch,ms])
        samples[platform,mode,level,start][rev].append(ms)
with (root/'medians.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['platform','workload','difficulty','start','original_ms','pr715_ms','pr716_ms','original_speedup','parent_speedup'])
    for key,groups in sorted(samples.items()):
        assert all(len(groups[v])==4 for v in ('base','parent','draft'))
        base,parent,draft = (statistics.median(groups[v]) for v in ('base','parent','draft'))
        w.writerow([*key,*[round(x,3) for x in (base,parent,draft,base/draft,parent/draft)]])
