import csv
import re
from pathlib import Path
from statistics import median

root=Path(__file__).resolve().parent
samples=[]
assertions={}
for group,expected in [('linux',12),('windows',12),('zh',8),('trace',6)]:
    files=list((root/group).glob('[1-9]*-*.log'))
    assert len(files)==expected,(group,len(files))
    assertions[group]=0
    for file in files:
        trial,revision=file.stem.split('-')
        raw=file.read_text()
        assert 'All tests passed!' in raw,file
        assertions[group]+=int(re.search(r'Asserts\s+(\d+)',raw)[1])
        actions=re.findall(r'PANEL_TIME (\w+) (\d+) (\d+)',raw)
        assert [a for a,*_ in actions]==['first_open','first_read','reply'],file
        for a,dispatch,frame in actions:
            for phase,val in [('dispatch',dispatch),('frame',frame)]:
                samples.append((group,int(trial),revision,a,phase,int(val)/1000))
        draw,adopt,frames=map(int,re.search(r'REPLY_PHASE (\d+) (\d+) (\d+)',raw).groups())
        assert 0<draw<=adopt and frames>=1
        samples.extend([(group,int(trial),revision,'reply','pending_draw',draw/1000),(group,int(trial),revision,'reply','adopt',adopt/1000)])
with (root/'samples.csv').open('w') as f:
    w=csv.writer(f);w.writerow(['series','trial','revision','action','phase','ms']);w.writerows(sorted(samples))
with (root/'medians.csv').open('w') as f:
    w=csv.writer(f);w.writerow(['series','action','phase','original_ms','replay_ms','combined_ms','original_over_combined','replay_over_combined'])
    for group,action,phase in dict.fromkeys((s[0],s[3],s[4]) for s in samples if s[0]!='trace'):
        values={}
        for rev in ('base','parent','draft'):
            times=[s[-1] for s in samples if (s[0],s[2],s[3],s[4])==(group,rev,action,phase)]
            if times:
                assert len(times)==4
                values[rev]=median(times)
        b=values.get('base');p=values['parent'];d=values['draft']
        w.writerow([group,action,phase,round(b,3) if b else '',round(p,3),round(d,3),round(b/d,3) if b else '',round(p/d,3)])
images={}
traces=[]
for file in (root/'trace').glob('[1-9]*-*.log'):
    trial,rev=file.stem.split('-')
    rows=re.findall(r'CONTACT_IMAGE (open|read) ([a-f0-9]{64}) ([^\n]+)',file.read_text())
    assert len(rows)==2
    for phase,digest,layout in rows:
        images.setdefault(phase,set()).add((digest,layout.strip()))
    for phase,method,elapsed in re.findall(r'CONTACT_PHASE (\w+) (\w+) (\d+)',file.read_text()):
        traces.append((int(trial),rev,phase,method,int(elapsed)/1000))
with (root/'phases.csv').open('w') as f:
    w=csv.writer(f);w.writerow(['trial','revision','action','method','ms']);w.writerows(sorted(traces))
print('Assertions',assertions)
print('Captured panel, geometry and focus',images)
print('First-open typography, calls and milliseconds by process')
for trial in sorted({t[0] for t in traces}):
    vals=[t for t in traces if t[0]==trial and t[2:4]==('first_open','_apply_typography')]
    print(trial,vals[0][1],[t[-1] for t in vals])
