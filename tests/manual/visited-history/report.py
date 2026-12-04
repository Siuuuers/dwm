import csv,json,sys
from pathlib import Path
from statistics import median
folder=Path(sys.argv[1])
cases=['1','7','dual']
proofs={}
metrics={}
rows=[]
for case in cases:
    for build in ['base','index']:
        values={'project':[],'frame':[]}
        for pair in range(1,6):
            text=(folder/f'{build}-{case}-{pair}.log').read_text()
            (hist,)=[json.loads(l[8:]) for l in text.splitlines() if l.startswith('HISTORY ')]
            (proj,)=[json.loads(l[8:]) for l in text.splitlines() if l.startswith('PROJECT ')]
            assert len(proj['us'])==21 and proj['sections']==(1 if case=='1' else 3)
            assert hist['rows']=={'1':1,'7':47,'dual':94}[case]
            assert hist['line']==('line.Day1.one' if case=='1' else 'line.Day7.untouched.impulse.004')
            if case!='1':assert 'Verified original manual slot bytes' in text
            fingerprint=(hist['pixels'],hist['text_hash'],hist['scroll'],proj['rows'])
            assert fingerprint==proofs.setdefault(case,fingerprint)
            values['frame'].append(hist['open_ms'])
            values['project'].append(median(proj['us'][1:])/1000)
            for n,us in enumerate(proj['us']):
                rows.append([case,build,pair,'project',n,us/1000])
            rows.append([case,build,pair,'first_frame',0,hist['open_ms']])
        metrics[case,build]=values
with (folder/'samples.csv').open('w',newline='') as file:
    writer=csv.writer(file)
    writer.writerow(['route','revision','pair','measurement','trial','milliseconds'])
    writer.writerows(rows)
print('| Route | Measurement | Baseline | Draft | Speedup | Faster pairs |')
print('|---|---|---:|---:|---:|---:|')
for case in cases:
    for k in ['project','frame']:
        a,b=(metrics[case,v][k] for v in ['base','index'])
        label={'1':'Day 1 English','7':'Day 7 English','dual':'Day 7 bilingual'}[case]
        meas='Warm projection' if k=='project' else 'Click to drawn frame'
        print(f'| {label} | {meas} | {median(a):.3f} ms | {median(b):.3f} ms | {median(a)/median(b):.2f}× | {sum(y<x for x,y in zip(a,b))}/5 |')
