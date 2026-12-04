from pathlib import Path
import csv,json
from statistics import median
p=Path(__file__).resolve().parent
facts={}; rows=[]
def records(log,kind):return [json.loads(s.partition(' ')[2]) for s in log.splitlines() if s.startswith(kind+' ')]
for platform,folder in [('Linux',p),('Windows',p/'windows'),('Linux-first',p/'first'),('Windows-first',p/'first/windows')]:
    pixels={};samples={}
    for v in ('base','draft'):
        samples[v]={'yes':[],'pass':[]}
        for i in range(1,5):
            f=folder/f'{v}-{i}.log';log=f.read_text()
            complete='All tests passed' if platform.startswith('Linux') else 'VERIFIED_CHOICE '
            assert complete in log and 'AUTHORED_SELF_TALK_CHOICES_COMPLETED' in log,f
            if platform.endswith('-first'):
                assert records(log,'CACHE')==[['Day1.photo.default',False,False],['Day1.photo.yes',False,False]], f
            obs=records(log,'CHOICE');assert [r[0] for r in obs]==['pass','yes']
            for choice,line,dispatch,elapsed,image,caption,speech,assigned in obs:
                assert assigned==choice and elapsed>=dispatch>0 and len(image)==64
                outcome=[line,caption,speech,assigned]
                assert facts.setdefault(choice,outcome)==outcome
                pixels.setdefault((choice,v),set()).add(image)
                samples[v][choice].append([dispatch/1000,elapsed/1000])
    for choice in ('pass','yes'):
        row=[platform,choice]
        a=samples['base'][choice];b=samples['draft'][choice]
        for i in range(2):row += [round(median(r[i] for r in a),2),round(median(r[i] for r in b),2),sum(y[i]<x[i] for x,y in zip(a,b))]
        row += [len(pixels[(choice,'base')]),len(pixels[(choice,'draft')]),len(pixels[(choice,'draft')]-pixels[(choice,'base')])]
        rows.append(row);print(*row)
with (p/'timings.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow('platform choice baseline_dispatch_ms draft_dispatch_ms faster_dispatch_pairs baseline_frame_ms draft_frame_ms faster_frame_pairs baseline_images draft_images draft_only_images'.split());w.writerows(rows)
for v in ('base','draft'):
    groups={}
    for path in sorted((p/'ledger').glob(v+'-*.log')):
        log=path.read_text();assert 'All tests passed' in log
        spans=records(log,'LEDGER');assert len(spans)==2
        for line,calls,time in spans:groups.setdefault(line,[]).append([calls,time])
    assert len(groups)==2
    for line,samples in groups.items():
        assert len(samples)==2
        print('Ledger',v,line,'calls / microseconds (both processes)',samples)

for folder in (p/'stages', p/'first/stages',p/'compiler'):
    groups={}
    for i in range(1,4):
        log=(folder/f'base-{i}.log').read_text()
        assert 'All tests passed' in log
        spans=records(log,'STAGES');assert len(spans)==2
        for line,stages in spans:
            for name,(calls,usec) in stages.items():
                groups.setdefault((line,name),[]).append([calls,usec])
    with (folder/'summary.csv').open('w',newline='') as f:
        w=csv.writer(f);w.writerow(['line','inclusive_section','median_calls','median_us'])
        for (line,name),values in sorted(groups.items()):
            assert len(values)==3
            w.writerow([line,name,*[median(v) for v in zip(*values)]])
