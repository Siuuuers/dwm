import csv
from pathlib import Path
from statistics import median

def summary(folder):
    rows = list(csv.DictReader(open(folder/'samples.csv')))
    by_workload = {}
    for version in ('base','candidate'):
        def get(pair, trial, load):
            return next(float(r['milliseconds']) for r in rows if r['variant']==version and int(r['pair'])==pair and int(r['trial'])==trial and r['workload']==load)
        for name in ('First seven-day parse','Warm seven-day parse','Day 7 English History','Day 7 bilingual History'):
            values = []
            for pair in range(1,6):
                if name.startswith('First'):
                    values.append(sum(get(pair,0,str(d)) for d in range(1,8)))
                elif name.startswith('Warm'):
                    values.append(median(sum(get(pair,t,str(d)) for d in range(1,8)) for t in range(1,5)))
                else:
                    values.append(get(pair,0,'Day 7 open' if 'English' in name else 'Day 7 dual'))
            by_workload.setdefault(name,{})[version]=values
    out=['| Workload | Baseline median | Draft median | Speedup | Pairs faster |','|---|---:|---:|---:|---:|']
    for n,vs in by_workload.items():
        a,b=vs.values()
        out.append(f'| {n} | {median(a):.1f} ms | {median(b):.1f} ms | {median(a)/median(b):.2f}× | {sum(y<x for x,y in zip(a,b))}/5 |')
    return '\n'.join(out)
if __name__=='__main__':
    import sys
    print(summary(Path(sys.argv[1])))
