import csv
import json
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
reference = {}
samples = []
summaries = []
def validated(path):
    lines = path.read_text().splitlines()
    assert not any(x.startswith(('ERROR:', 'SCRIPT ERROR:')) for x in lines), path
    return lines

def write_csv(name, header, data):
    with (root/name).open('w',newline='') as stream:
        writer = csv.writer(stream)
        writer.writerow(header)
        writer.writerows(data)

for host, folder in [('Linux',root),('Windows',root/'windows')]:
    for version in ['base','draft']:
        for trial in range(1,7):
            case = f'{version}-{trial}.log'
            micro = validated(folder/'micro'/case)
            signatures = [x for x in micro if x.startswith(('STATE ', 'EDGE '))]
            assert len(signatures)==8 and reference.setdefault('events',signatures)==signatures
            held = {int(i):[int(n),int(b)] for _,i,n,b in (x.split() for x in micro if x.startswith('HELD '))}
            assert sorted(held)==list(range(1,8))
            repeat_us = []
            for line in micro:
                if line.startswith('US '):
                    _,i,raw = line.split(' ',2)
                    timings = json.loads(raw)
                    assert len(timings)==6
                    repeat_us.append(median(timings[1:]))
                    samples.append([host,version,trial,int(i),*held[int(i)],*timings])
            assert len(repeat_us)==7
            render = validated(folder/'render'/case)
            caption, = [x for x in render if x.startswith('CAPTION ')]
            assert reference.setdefault('caption',caption)==caption
            opening, = [int(x.split()[1]) for x in render if x.startswith('OPEN_US ')]
            summaries.append([host,version,trial,sum(v[0] for v in held.values()),sum(v[1] for v in held.values()),sum(repeat_us),opening])
write_csv('samples.csv',['host','revision','trial','day','held_objects','held_bytes',*[f'parse_us_{i}' for i in range(6)]],samples)
fields=['objects_across_days','bytes_across_days','repeat_parse_sum_us','opening_us']
write_csv('processes.csv',['host','revision','trial',*fields],summaries)
results=[]
for host in ['Linux','Windows']:
    for j,field in enumerate(fields,3):
        b,d=[median(x[j] for x in summaries if x[:2]==[host,v]) for v in ['base','draft']]
        results.append([host,field,b,d,b-d,b/d])
        print(host,field,b,d,b-d,round(b/d,3))
write_csv('medians.csv',['host','metric','baseline','draft','baseline_minus_draft','baseline_over_draft'],results)
live=[]
for variant in ['base','draft']:
    for i in range(1,4):
        lines=validated(root/'live'/f'{variant}-{i}.log')
        assert reference['caption'] in lines
        row=[variant,i]
        for name in ['TITLE_HELD','READ_HELD']:
            record,=[l for l in lines if l.startswith(name+' ')]
            row.extend(map(int, record.split()[1:]))
        live.append([*row,row[4]-row[2],row[5]-row[3]])
write_csv('live-opening.csv',['revision','trial','title_objects','title_bytes','opening_objects','opening_bytes','delta_objects','delta_bytes'],live)
for variant in ['base','draft']:
    print('Linux live opening',variant, [median(r[i] for r in live if r[0]==variant) for i in (4,5,6,7)])
for variant in ['base','draft']:
    editor, = [x for x in validated(root/'editor'/f'{variant}-1.log') if x.startswith('AUTHORING ')]
    assert reference.setdefault('authoring',editor)==editor
