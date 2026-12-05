from pathlib import Path
import csv,json,math,random,statistics
from collections import defaultdict
root=Path(__file__).resolve().parent
samples=[]
state={}
def records(lines,k):
    return [json.loads(l[len(k)+1:]) for l in lines if l.startswith(k+' ')]
def surfaces(lines):
    return [records(lines,k) for k in ('LAUNCHER','APP','OUTCOME')]
reference=surfaces((root/'reference.log').read_text().splitlines())
def write(name,header,rows):
    with (root/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(header.split());w.writerows(rows)
frame_counts=[]
groups=defaultdict(dict)
for route in ['fresh','restore','pack']:
    d=root if route=='fresh' else root/route
    for host in (['windows'] if route=='pack' else ['linux','windows']):
        for trial in (d/'order.txt').read_text().splitlines():
            v,idx=trial.split('-');idx=int(idx)
            path=d/host/(trial+'.log')
            lines=path.read_text().splitlines()
            assert 'RUNTIME_AT_CLICK false' in lines and not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines),path
            def val(key):
                x,=records(lines,key)
                return x
            def sample(key,us):
                assert us>=0
                samples.append([route,host,v,idx,key,us/1000])
                groups[route,host,key][v,idx]=us/1000
            if route!='restore':
                assert surfaces(lines)==reference
                start,left,end,ev=val('PHASES')
                ready=next(t for t,k in ev if k.endswith('|true'))
                assert start<=ready<=left<=end and end-start==val('OPEN_US')
                sample('engine_uptime_at_title',start)
                sample('click_to_ready',ready-start)
                sample('ready_to_caption',end-ready)
                sample('click_to_caption',end-start)
                sample('engine_uptime_at_caption',end)
                gaps=val('GAPS')
                assert sum(gaps)==end-start and min(gaps)>=0
                # Remove partial intervals at both measurement boundaries.
                gaps=gaps[1:-1]
                frame_counts.append([route,host,v,idx,len(gaps),*[sum(g>threshold for g in gaps) for threshold in (25000,33333,50000,100000)]])
                sample('longest_frame_interval',max(gaps))
                sample('p95_frame_interval',sorted(gaps)[math.ceil(len(gaps)*.95)-1])
                active=[]
                for (t,key),(stop,_) in zip(ev,ev[1:]+[[end,'']]):
                    phase,p,installed,ready_flag=key.split('|')
                    if p.startswith('res://scripts/application/restore/') and ready_flag=='false':
                        active.append((p,t,stop))
                assert active and all(('RestoreParticipantScripts.gd' in p)==(v=='group') for p,_,_ in active),path
                sample('participant_request_intervals',sum(stop-t for _,t,stop in active))
                for label,dispatch,draw in records(lines,'TIMING'):
                    sample(label+'_draw',draw)
            else:
                assert 'Verified original manual slot bytes' in lines
                assert val('OUTCOME')==['line.Day7.untouched.impulse.004','662389c739d6f6af2349dcf9f39bf1119279b9f6b66f5d49bc328f8302003947',True]
                for key in ['LOGIN_TO_DRAWER_US','LOGIN_TO_CAPTION_US','LOAD_US','LOAD_AND_PANEL_US']:
                    sample(key.lower().removesuffix('_us'),val(key))
                openings=records(lines,'COMPUTER')
                assert len(openings)==3
                for i,c in enumerate(openings):
                    assert c['trial']==i and c['surface']=='challenge' and c['detail']['phase']=='never_started'
                    record=[c[k] for k in ['line','surface','focus','detail']]
                    assert state.setdefault((host,i),record)==record
                    sample(f'challenge_draw_{i+1}',c['draw'])
summary=[]
for (route,host,metric),v in sorted(groups.items()):
    n=6 if route=='restore' else 12
    assert len(v)==2*n
    a=[v['base',i] for i in range(1,n+1)]
    b=[v['group',i] for i in range(1,n+1)]
    diffs=[y-x for x,y in zip(a,b)]
    median=statistics.median
    rng=random.Random(744)
    boot=sorted(median(rng.choices(diffs,k=n)) for _ in range(10000))
    summary.append([route,host,metric,round(median(a),3),round(median(b),3),round(median(diffs),3),round(boot[249],3),round(boot[9749],3),sum(d<0 for d in diffs),n])
write('samples.csv','route host variant pair metric milliseconds',samples)
write('summary.csv','route host metric baseline_ms grouped_ms median_paired_change_ms bootstrap_95_low_ms bootstrap_95_high_ms faster_pairs pairs',summary)

write('frame-counts.csv','route host variant pair full_intervals over_25ms over_33ms over_50ms over_100ms',frame_counts)
