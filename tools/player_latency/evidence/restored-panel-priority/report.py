import csv
import json
from collections import defaultdict
from pathlib import Path
from statistics import median

root=Path(__file__).resolve().parent
samples=[]
readiness=[]
states={}
loader_states=[]
for cohort in ['profile','priority','fresh','stack','load','selective','select-fresh']:
    folder=root if cohort=='profile' else root/cohort
    for host in ['linux','windows']:
        for variant in ['base','trace']:
            for trial in range(1,7):
                path=folder/host/f'{variant}-{trial}.log'
                lines=path.read_text().splitlines()
                assert not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines),path
                def records(key):
                    return [json.loads(l[len(key)+1:]) for l in lines if l.startswith(key+' ')]
                def value(key):
                    v,=records(key)
                    return v
                held=value('WARM')
                for name,ready in held.items():
                    readiness.append([cohort,host,variant,trial,name,int(ready)])
                def sample(label,us):
                    assert us>=0,(label,us)
                    samples.append([cohort,host,variant,trial,label,us/1000])
                if cohort=='load':
                    active,pending,cached,status=value('LOADER')
                    loader_states.append([host,variant,trial,active,'|'.join(pending),int(cached),status])
                outcome=value('OUTCOME')
                if cohort in ['fresh','select-fresh']:
                    assert 'RUNTIME_AT_CLICK false' in lines and outcome[:4]==['line.Day1.one','line.Day1.one','a36a4358c44971b184ea5670c4470890a5bd45d228c1232287219aa1d9a8086e',True]
                    state=[value('LAUNCHER'),records('APP'),outcome]
                    assert len(state[0][0])==6 and len(state[1])==3 and states.setdefault((host,cohort),state)==state,path
                    sample('new_account_to_caption',value('OPEN_US'))
                    for action,dispatch,draw in records('TIMING'):
                        sample(action+'_dispatch',dispatch)
                        sample(action+'_draw',draw)
                    continue
                assert outcome==['line.Day7.untouched.impulse.004','662389c739d6f6af2349dcf9f39bf1119279b9f6b66f5d49bc328f8302003947',True] and 'Verified original manual slot bytes' in lines
                if cohort in ['priority','stack','load','selective']:
                    sample('load_to_caption',value('LOAD_US'))
                    sample('load_through_first_panel',value('LOAD_AND_PANEL_US'))
                clicks=records('COMPUTER')
                assert len(clicks)==3
                for i,r in enumerate(clicks):
                    assert r['trial']==i and r['surface']=='challenge' and r['detail']['phase']=='never_started'
                    state=[r[k] for k in ['line','focus','detail']]
                    assert states.setdefault((host,'challenge',i),state)==state,path
                    sample(f'open_{i+1}_draw',r['draw'])
                    sample(f'open_{i+1}_dispatch',r['dispatch'])
                    spans=r['spans']
                    if (cohort=='profile' and variant=='trace') or cohort=='load':
                        if i==0 and cohort=='load':
                            assert spans[-1][0]=='done'
                            sample('engine_to_panel_open_return',spans[-1][1])
                        for (name,start),(_,end) in zip(spans,spans[1:]):
                            sample(f'open_{i+1}_{name}',end-start)
                    else:
                        assert not spans
def write(name,header,data):
    with (root/name).open('w',newline='') as stream:
        writer=csv.writer(stream);writer.writerow(header);writer.writerows(data)
write('threaded-loader.csv',['host','revision','process','active_path','pending_paths','resource_cached','thread_status'],loader_states)
write('samples.csv',['cohort','host','revision','process','interval','ms'],samples)
write('loader-state.csv',['cohort','host','revision','process','resource','loader_ready'],readiness)
groups=defaultdict(list)
for cohort,host,v,i,metric,ms in samples:groups[cohort,host,v,metric].append(ms)
rows=[]
for key,ms in sorted(groups.items()):
    assert len(ms)==6
    rows.append([*key,round(min(ms),3),round(median(ms),3),round(max(ms),3)])
write('summary.csv',['cohort','host','revision','metric','min_ms','median_ms','max_ms'],rows)
for row in rows:
    if row[3] in ['open_1_load_script','open_1_construct','open_1_mount','open_1_draw','open_draw','load_through_first_panel','new_account_to_caption']:
        print(*row)
