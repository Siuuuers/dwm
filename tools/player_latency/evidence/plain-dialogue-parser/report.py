import csv
import json
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
signature = {}
rows = []
results = []
def read(path):
    lines = path.read_text().splitlines()
    assert not any(x.startswith(('SCRIPT ERROR:', 'ERROR:')) for x in lines), path
    return lines
for host, folder in [('Linux',root),('Windows',root/'windows')]:
    for version in ['base','draft']:
        for repetition in range(1,5):
            trial = f'{version}-{repetition}'
            lines = read(folder/'micro'/f'{trial}.log')
            values = [x for x in lines if x.startswith(('EDGE ','STATE '))]
            assert len(values)==8 and signature.setdefault('parse', values)==values, trial
            day_us = {}
            for line in lines:
                if line.startswith('US '):
                    _, day, samples = line.split(' ',2)
                    samples = json.loads(samples)
                    assert len(samples)==6
                    day_us[int(day)] = median(samples[1:])
                    rows.extend([host,version,repetition,day,i,t] for i,t in enumerate(samples))
            assert sorted(day_us)==list(range(1,8))
            lines = read(folder/'render'/f'{trial}.log')
            assert 'RESOLVED pass' in lines
            timeline = [json.loads(line[8:]) for line in lines if line.startswith('ADVANCE ')]
            visible = [[r[k] for k in ['line','from','text','controls','focus','revealing']] for r in timeline]
            assert len(visible)==30 and signature.setdefault('route',visible)==visible
            opening, = [int(l.split()[1]) for l in lines if l.startswith('OPEN_US ')]
            results.append([host,version,repetition,*day_us.values(),sum(day_us.values()),opening])
def write(name,fields,data):
    with (root/name).open('w',newline='') as f:
        writer=csv.writer(f);writer.writerow(fields);writer.writerows(data)
write('samples.csv',['host','revision','process','day','iteration','parse_us'],rows)
fields=['day_'+str(i) for i in range(1,8)]+['seven_day_sum','new_account_to_drawn_opening']
write('processes.csv',['host','revision','process']+[f+'_us' for f in fields], results)
summary = []
for host in ['Linux','Windows']:
    for i,label in enumerate(fields,3):
        b,d=[median(r[i] for r in results if r[:2]==[host,v])/1000 for v in ['base','draft']]
        summary.append([host,label,round(b,3),round(d,3),round(b/d,3)])
write('medians.csv',['host','workload','baseline_ms','draft_ms','baseline_over_draft'],summary)
print('\n'.join(str(r) for r in summary))
