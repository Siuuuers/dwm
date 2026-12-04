import csv,json,sys
from pathlib import Path
from statistics import median
folder=Path(sys.argv[1])
proofs={}
metrics={}
rows=[]
for case in ('day1','day7','dual'):
    for variant in ('base','reuse'):
        values={'first':[],'repeat':[]}
        for pair in range(1,6):
            text=(folder/f'{variant}-{case}-{pair}.log').read_text()
            opens=[json.loads(l[8:]) for l in text.splitlines() if l.startswith('HISTORY ')]
            assert [r['trial'] for r in opens]==[0,1,2,3]
            if case!='day1': assert 'Verified original manual slot bytes' in text
            for r in opens:
                assert r['rows']=={'day1':1,'day7':47,'dual':94}[case]
                assert r['line']==('line.Day1.one' if case=='day1' else 'line.Day7.untouched.impulse.004')
                check=[r[k] for k in ('text_hash','pixels','scroll')]
                assert check==proofs.setdefault(case,check)
                rows.append([variant,case,pair,r['trial'],r['dispatch_ms'],r['open_ms']])
            values['first'].append(opens[0]['open_ms'])
            values['repeat'].append(median(x['open_ms'] for x in opens[1:]))
        metrics[case,variant]=values
with (folder/'samples.csv').open('w',newline='') as file:
    w=csv.writer(file);w.writerow(['revision','route','pair','trial','dispatch_ms','click_to_draw_ms']);w.writerows(rows)
print('| Route | Open | Baseline | Draft | Speedup | Faster pairs |')
print('|---|---|---:|---:|---:|---:|')
for case in ('day1','day7','dual'):
    for k in ('first','repeat'):
        a,b=(metrics[case,v][k] for v in ('base','reuse'))
        name={'day1':'Day 1 English','day7':'Day 7 English','dual':'Day 7 bilingual'}[case]
        print(f'| {name} | {k} | {median(a):.2f} ms | {median(b):.2f} ms | {median(a)/median(b):.2f}× | {sum(y<x for x,y in zip(a,b))}/5 |')
