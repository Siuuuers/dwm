import json
from pathlib import Path
from statistics import median
root=Path(__file__).resolve().parent
def rows(p, tag):
    return [json.loads(l[len(tag)+1:]) for l in p.read_text().splitlines() if l.startswith(tag+' ')]
def check(path,count,windows):
    draws,saves,resumed=[rows(path,tag) for tag in ('DRAWER','SAVE','RESTORED')]
    assert len(draws)==len(saves)==len(resumed)==4
    assert 'SCRIPT ERROR' not in path.read_text()
    if windows: assert json.loads((root/'windows/run.json').read_text())['conclusion']=='success'
    else: assert "Verified original manual slot bytes" in path.read_text()
    for i,(d,a,r) in enumerate(zip(draws,saves,resumed)):
        assert d['count']==count and d['trial']==a['trial']==r['trial']==i
        assert a['focus']=='Drawer2' and a['accessible']==a['status']=='Saved' and a['selected']=='slot:1'
        assert r['focus']==r['a11y']=='Save' and r['line']==a['line']=='line.Day7.untouched.impulse.004'
        for n,(state,name) in enumerate(d['slots'],1):
            assert state==('occupied' if n<=count else 'empty')
            assert name==f"Slot {n}, "+('16:54' if n<=count else 'Empty')
    return draws,saves
def summarize(platform,counts):
    for n in counts:
        runs={}
        for v,win in [('parent','base'),('trial','candidate')]:
            runs[v]=[check(root/f'{v}-{i}-{n}.log' if platform=='Linux' else root/'windows/samples'/f'7-{n}-{win}-{i}.log',n,platform=='Windows') for i in (1,2,3)]
        for label,part,key in [('drawer',0,'draw'),('F5 dispatch',1,'dispatch'),('Saved draw',1,'draw')]:
            paired=[[median(r[key] for r in a[part])/1000 for a in runs[v]] for v in ('parent','trial')]
            print(platform,n,label,'ms',*[round(median(x),2) for x in paired],'faster pairs',sum(a>b for a,b in zip(*paired)))
summarize('Linux',(1,4,7))
if (root/'windows/samples').exists(): summarize('Windows',(1,7))
for n in (1,4,7):
    for v in ('parent','trial'):
        path=root/'trace'/f'{v}-{n}.log';check(path,n,False)
        obs=rows(path,'DWM_SAVE_LOAD_PROFILE')
        for prefix in ('drawer','f5'):
            groups=[[r for r in obs if r['scope']=='backup_inspection' and r['context']==f'{prefix}-{i}' and r['locator'].startswith('slot:')] for i in range(4)]
            assert all(group for group in groups)
            print(n,v,prefix,'manual inspections per action',[len(g) for g in groups],
                  'median combined ms',round(median(sum(r['elapsed_us'] for r in group) for group in groups)/1000,3),
                  'median parse ms',round(median(sum(r.get('parse_us',0) for r in group) for group in groups)/1000,3))
cases=[rows(root/'revision'/f'{v}.log','REVISION') for v in ('parent','trial')]
assert len(cases[0])==5 and cases[0]==cases[1]
assert [r['after'][0] for r in cases[0]]==['occupied','empty','unavailable','occupied','occupied']
assert ['16:54' in r['after'][1] for r in cases[0]]==[True,False,False,False,True]
assert '17:54' in cases[0][3]['after'][1]
print('Slot revision observations:',cases[0])
paired={v:[check(root/'global'/f'{v}-{i}.log',7,False) for i in (1,2,3)] for v in ('baseline','trial')}
for label,k,metric in [('drawer',0,'draw'),('F5 dispatch',1,'dispatch'),('Saved draw',1,'draw')]:
    medians=[[median(x[metric] for x in group[k])/1000 for group in paired[v]] for v in paired]
    print('86604a57 vs both drafts, seven slots',label,*[round(median(x),2) for x in medians],'faster pairs',sum(a>b for a,b in zip(*medians)))
state=[]
for v in ("baseline","parent","trial"):
    p=root/'state'/f'{v}.log'
    check(p,7,False)
    state.append(rows(p,'STATE'))
assert len(state[0])==4 and state[0]==state[1]==state[2]
print("All four corresponding Day 7 quick saves matched across the project baseline and both trial configurations apart from saved_time.")
