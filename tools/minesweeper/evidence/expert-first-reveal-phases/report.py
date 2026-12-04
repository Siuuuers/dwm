from pathlib import Path
from statistics import median
import json
root=Path(__file__).resolve().parent
def records(path, kind):
    return [json.loads(s[len(kind)+1:]) for s in path.read_text().splitlines() if s.startswith(kind+' ')]
def first(path):
    r,=records(path,'FIRST_DRAW')
    r.pop('draw');r.pop('dispatch')
    return r
ref = first(root/'base-1.log')
ref_flags = [r[5:] for r in records(root/'base-1.log','FLAG')]
assert len(ref_flags)==8
timings={}
appearance=None
for directory, count in ((root,6),(root/'detail',3)):
    for variant in ('base','both'):
        samples=[]; details=[]
        for i in range(1,count+1):
            path=directory/f'{variant}-{i}.log'
            assert first(path)==ref and [r[5:] for r in records(path,'FLAG')]==ref_flags
            log=path.read_text()
            assert 'RETURNED line.Day1.011' in log and 'Verified original manual slot bytes' in log
            phases,=records(path,'PHASES')
            assert sum(phases[:3])==phases[3] and min(phases)>0
            samples.append([t/1000 for t in phases])
            if directory!=root:
                d,=records(path,'DETAIL')
                assert len(d[5])==2 and len(d[5][1])==len(d[6])==64 and len(d[2])==10
                if appearance is None: appearance=d[5:]
                assert appearance==d[5:]
                details.append([d[0]/1000,d[1]/1000,d[2][0]/1000,d[2][1]/1000,d[2][5]/1000,d[4]])
        if directory==root:
            timings[variant]=samples
            print(variant,'six launch medians (dispatch, after dispatch to pre-draw, pre- to post-draw, total ms)',[round(median(c),2) for c in zip(*samples)])
        else:
            print(variant,'diagnostic medians (command, presentation, validation, layout, worksheet ms, cell draws)',[round(median(c),2) for c in zip(*details)])
for a,b in zip(timings['base'],timings['both']):
    print('paired trial: combined minus baseline ms', [round(y-x,2) for x,y in zip(a,b)])
print('combined faster in N of 6 pairs', [sum(b[i]<a[i] for a,b in zip(timings['base'],timings['both'])) for i in range(4)])
print('Verified each first-reveal outcome, subsequent eight flags/unflags, held and restored caption, and original slot bytes across all 18 processes.')
print('Visible panel pixel hash and all 484 cell accessibility names and descriptions matched across diagnostic runs.',appearance)
