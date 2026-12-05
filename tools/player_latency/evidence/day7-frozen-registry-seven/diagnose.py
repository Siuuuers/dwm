from pathlib import Path
from statistics import median
import csv
import re
from report import trial,records

def phases(path):
    marks,=records(path,'TIMELINE')
    # Only the cold configure/expand call inside the initial Load dispatch is timed here.
    times={}
    for name,t,_ in marks:
        if name=='load.dispatched':break
        times.setdefault(name,t)
    def span(group,a,b):
        start=times[f'{group}.{a}']
        end=times[f'{group}.{b}']
        assert end>=start
        return (end-start)/1000
    config='_configure_scene_observed_body'
    expand='expanded_checkpoint_view'
    return {'Build registry rows':span(config,1,2),'Validate registry':span(config,2,3),
            'Index registry rows':span(config,3,4),'Full session configuration':span(expand,1,2),
            'Restore player':span(expand,2,3),'Checkpoint expansion through capture':span(expand,0,5)}

rows=[]
for i in range(4):
    paths=[Path('trace',f'dual-{i}-{v}.log') for v in ('base','three')]
    states=[trial(p) for p in paths]
    assert states[0][:3]==states[1][:3]
    a,b=map(phases,paths)
    for name in a:
        rows.append([i,name,a[name],b[name],a[name]-b[name]])
with open('trace/paired.csv','w') as f:
    w=csv.writer(f);w.writerow(['pair','phase','seven_drafts_ms','prototype_ms','saving_ms']);w.writerows(rows)
for name in a:
    group=[r for r in rows if r[1]==name]
    print('Traced Linux dual',name,*(round(median(r[j] for r in group),3) for j in (2,3,4)),sum(r[4]>0 for r in group),'/',len(group))
files=list(Path('tests').glob('test_*.log'));assert len(files)==5
passed=assertions=0
for p in files:
    s=p.read_text()
    assert 'All tests passed!' in s and 'SCRIPT ERROR' not in s,p
    passed+=int(re.search(r'Passing Tests\s+(\d+)',s)[1])
    assertions+=int(re.search(r'Asserts\s+(\d+)',s)[1])
print('Five focused candidate suites:',passed,'tests and',assertions,'assertions passed')
