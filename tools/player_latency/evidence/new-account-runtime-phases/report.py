from collections import defaultdict
import csv
import json
from pathlib import Path
import random
from statistics import median
root=Path(__file__).resolve().parent

def records(lines,tag):
    return [json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
def surfaces(lines):
    return [records(lines,k) for k in ('LAUNCHER','APP','OUTCOME')]
reference=surfaces((root/'reference.log').read_text().splitlines())
assert [len(x) for x in reference]==[1,3,1] and reference[2][0][0]=='line.Day1.one'
metrics=defaultdict(dict)
samples=[]
resources=[]
def write(name,cols,rows):
    with (root/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(cols.split());w.writerows(rows)
for host in ['linux','windows']:
    for trial in (root/'order.txt').read_text().splitlines():
        variant,pair=trial.split('-')
        lines=(root/host/(trial+'.log')).read_text().splitlines()
        assert not any(l.startswith(('ERROR:', 'SCRIPT ERROR:')) for l in lines) and 'RUNTIME_AT_CLICK false' in lines
        assert surfaces(lines)==reference
        (phase,)=records(lines,'PHASES')
        start,menu_gone,end,events=phase
        ready=next(t for t,k in events if k.endswith('|true'))
        assert start<=ready<=menu_gone<=end and end-start==records(lines,'OPEN_US')[0]
        assert all(start<=t<=end for t,k in events)
        def sample(key,us):
            ms=us/1000;metrics[host,key][variant,int(pair)]=ms;samples.append([host,variant,pair,key,ms])
        sample('engine_ticks_at_click',start)
        sample('click_to_runtime_observed_ready',ready-start)
        sample('ready_to_title_exit_observed',menu_gone-ready)
        sample('title_exit_to_drawn_caption',end-menu_gone)
        sample('click_to_drawn_caption',end-start)
        sample('engine_ticks_at_drawn_caption',end)
        # Attribute at most one active request per frame interval. Other work may overlap it.
        active={}
        for (t,key),(stop,_) in zip(events,events[1:]+[[end,'']]):
            assert stop>=t
            ph,path,index,ready_flag=key.split('|')
            resources.append([host,variant,pair,(t-start)/1000,(stop-t)/1000,ph,path,index,ready_flag])
            if ready_flag=='false' and path:
                active[path]=active.get(path,0)+stop-t
        owners=['DialogicBridge.gd','GameState.gd','SceneRouter.gd']
        owner_total=0
        for name in owners:
            us=active.get('res://autoload/'+name,0)
            sample('active_'+name,us);owner_total+=us
        sample('three_active_requests',owner_total)
        for label,dispatch,draw in records(lines,'TIMING'):
            sample(label+'_draw',draw)
write('samples.csv','host variant pair metric milliseconds',samples)
write('phases.csv','host variant pair offset_ms observed_duration_ms loader_phase active_request installed_owner_count runtime_ready',resources)
summary=[]
for (host,key),v in sorted(metrics.items()):
    assert len(v)==24
    base=[v['base',i] for i in range(1,13)]
    four=[v['four',i] for i in range(1,13)]
    diffs=[b-a for a,b in zip(base,four)]
    rng=random.Random(743)
    boot=sorted(median(rng.choices(diffs,k=len(diffs))) for _ in range(10000))
    summary.append([host,key,*[round(float(x),3) for x in (median(base),median(four),median(diffs),boot[249],boot[9749])],sum(d>0 for d in diffs)])
write('summary.csv','host metric baseline_median_ms four_draft_median_ms median_paired_change_ms bootstrap_95_low_ms bootstrap_95_high_ms slower_pairs_of_12',summary)
