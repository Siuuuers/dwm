from pathlib import Path
import csv,json
from collections import defaultdict
from statistics import median
root=Path(__file__).resolve().parent
states={}
samples=[]
cache=[]
groups=defaultdict(dict)
for route,d,tag in [('save','deferred','DRAWER'),('settings','settings','SETTING_OPEN'),('backup_only_save','backup-only-save','DRAWER'),('backup_only_settings','backup-only-settings','SETTING_OPEN')]:
    for host in ['linux','windows']:
        for v in ['base','trace']:
            for i in range(1,7):
                path=root/d/host/f'{v}-{i}.log'
                lines=path.read_text().splitlines()
                errs=[l for l in lines if l.startswith(('ERROR:','SCRIPT ERROR:'))]
                # Linux has no native system voice package in this runner.
                assert not errs or (host=="linux" and tag=="SETTING_OPEN" and set(errs)=={'ERROR: Parameter "synth" is null.'}), (path,errs)
                assert 'RUNTIME_AT_CLICK false' in lines
                def records(tag): return [json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
                def val(tag):
                    x,=records(tag);return x
                def sample(key,ms):
                    assert ms>=0
                    groups[route,host,key][v,i]=ms
                    samples.append([route,host,v,i,key,ms])
                sample('click_to_first_caption',val('OPEN_US')/1000)
                sample('click_through_first_action',val('THROUGH_US')/1000)
                cache.append([route,host,v,i,*val('CACHED')])
                outcome=val('OUTCOME')
                assert outcome[:2]==['line.Day1.one',False]
                state=[val('LOADED'),outcome]
                assert state[0]==['line.Day1.one','a36a4358c44971b184ea5670c4470890a5bd45d228c1232287219aa1d9a8086e']
                actions=records(tag)
                assert len(actions)==(4 if tag=='DRAWER' else 3)
                for index,action in enumerate(actions):
                    assert action['trial']==index
                    timekeys=['dispatch_ms','open_ms'] if tag=='DRAWER' else ['dispatch','draw']
                    for key in timekeys:sample(f'{key}_{index+1}',action[key]/(1 if tag=='DRAWER' else 1000))
                    state.append({k:val for k,val in action.items() if k not in timekeys})
                assert states.setdefault((route,host),state)==state,path
def write(name,header,values):
    with (root/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(header.split());w.writerows(values)
summary=[]
for (route,host,key),v in sorted(groups.items()):
    a=[v['base',i] for i in range(1,7)]; b=[v['trace',i] for i in range(1,7)]
    diffs=[y-x for x,y in zip(a,b)]
    summary.append([route,host,key,round(median(a),3),round(median(b),3),round(median(diffs),3),sum(x<0 for x in diffs)])
write('demand-samples.csv','route host variant pair metric ms',samples)
write('demand-summary.csv','route host metric baseline_ms prototype_ms median_paired_change_ms faster_pairs_of_6',summary)
write('demand-cache.csv','route host variant pair backup_cached settings_cached',cache)
