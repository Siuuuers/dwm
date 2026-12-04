import csv,json
from collections import defaultdict
from pathlib import Path
from statistics import median
root=Path(__file__).resolve().parent
proof={}
def read(path,day):
    lines=path.read_text().splitlines()
    assert not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines)
    rows=[json.loads(l[7:]) for l in lines if l.startswith('DRAWER ')]
    assert [r['trial'] for r in rows]==list(range(4))
    for r in rows:
        assert r['line']==('line.Day1.one' if day==1 else 'line.Day7.untouched.impulse.004')
        assert len(r['labels'])==9 and r['focus']=='Drawer2'
        check=[r[k] for k in ('pixels','line','labels','focus')]
        assert check==proof.setdefault(day,check)
    assert day==1 or 'Verified original manual slot bytes' in lines
    return rows
metrics=('dispatch','after_dispatch','click_to_draw')
def measure(row):
    return [row['dispatch_ms'],row['open_ms']-row['dispatch_ms'],row['open_ms']]
with (root/'phases.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['day','opening','phase','baseline_ms','baseline_repeat_ms','combined_ms','combined_minus_base_paired_ms','repeat_minus_base_paired_ms','combined_faster_than_base','combined_faster_than_repeat','pairs'])
    for day in (1,7):
        data={v:[read(root/f'{v}-{day}-{i}.log',day) for i in range(6)] for v in ('base','repeat','combined')}
        for stage,indices in [('first',[0]),('reopen',[1,2,3])]:
            for n,metric in enumerate(metrics):
                a,b,c=([median(measure(run[i])[n] for i in indices) for run in runs] for runs in data.values())
                def delta(a,b):return median(y-x for x,y in zip(a,b))
                w.writerow([day,stage,metric,*[round(value,3) for value in (median(a),median(b),median(c),delta(a,c),delta(a,b))],sum(y<x for x,y in zip(a,c)),sum(y<x for x,y in zip(b,c)),6])
if not (root/'trace/base-1-1.log').exists(): quit()
with (root/'spans.csv').open('w',newline='') as f:
    w=csv.writer(f); w.writerow(['revision','day','opening','method','median_calls','median_inclusive_ms','runs'])
    for version in ('base','combined'):
        for day in (1,7):
            times=defaultdict(list)
            for pair in (1,2,3):
                path=root/'trace'/f'{version}-{day}-{pair}.log'
                read(path,day)
                rows=[json.loads(l[6:]) for l in path.read_text().splitlines() if l.startswith('SPANS ')]
                assert len(rows)==4
                for r in rows:
                    sums=defaultdict(list)
                    for name,start,end in r['spans']:
                        assert r['start']<=start<=end<=r['end']
                        sums[name].append((end-start)/1000)
                    times['first' if r['trial']==0 else 'reopen'].append(sums)
            for stage,runs in times.items():
                for method in sorted(set().union(*runs)):
                    vals=[run.get(method,[]) for run in runs]
                    w.writerow([version,day,stage,method,median(map(len,vals)),round(median(map(sum,vals)),3),len(vals)])
if not (root/'proto/labels-7-6.log').exists(): quit()
with (root/'label-trial.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['day','opening','phase','combined_ms','prototype_ms','within_pair_delta_ms','faster_pairs','pairs'])
    for day in (1,7):
        data={v:[read(root/'proto'/f'{v}-{day}-{i}.log',day) for i in range(1,7)] for v in ('combined','labels')}
        for stage,indices in [('first',[0]),('reopen',[1,2,3])]:
            for n,metric in enumerate(metrics):
                a,b=([median(measure(run[i])[n] for i in indices) for run in runs] for runs in data.values())
                w.writerow([day,stage,metric,round(median(a),3),round(median(b),3),round(median(y-x for x,y in zip(a,b)),3),sum(y<x for x,y in zip(a,b)),6])
