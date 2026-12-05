from pathlib import Path
from statistics import median
from collections import defaultdict
import json,sys

root=Path(__file__).resolve().parent
default=root.parent/'day7-frozen-caption-registration'
previous=Path(sys.argv[1]) if len(sys.argv)>1 else default
names=['load.click','load.dispatched','frame.begin','scene.changed','frame.drawn','frame.begin','caption.admitted','frame.drawn','caption.drawn']
intervals={'Click to caption':(0,8),'Load dispatch':(0,1),'Dispatch to scene change':(1,3),'Scene change to first draw':(3,4),'First draw to caption admission':(4,6),'Admission to caption drawn':(6,8)}
def read(path):
    lines=path.read_text().splitlines()
    assert 'ROUTE_DONE' in lines and not any(l.startswith('SCRIPT ERROR') for l in lines),path
    if path.parent.name!='windows':assert 'Verified original manual slot bytes' in lines,path
    def item(key):
        row,=[json.loads(l[len(key)+1:]) for l in lines if l.startswith(key+' ')]
        return row
    marks=item('TIMELINE')
    assert [k for k,_,_ in marks]==names,path
    assert [f-marks[0][2] for _,_,f in marks]==[0,0,1,1,1,2,2,2,2],path
    elapsed=[v for _,v,_ in marks]
    assert sorted(elapsed)==elapsed
    restore=item('RESTORE')
    assert restore[0]=='line.Day7.untouched.impulse.004' and abs(elapsed[-1]-restore[1])<2000
    result={key:elapsed[b]-elapsed[a] for key,(a,b) in intervals.items()}
    if path.parent==root/'blocks':
        spans=defaultdict(list)
        for method,a,b in item('SPANS'):
            assert a<=b
            if b>elapsed[3] and a<elapsed[4]:
                spans[method].append((max(a,elapsed[3]),min(b,elapsed[4])))
        focus=['style.create_layout','style._attach_layout','art.refresh_art']
        occupied=[]
        for method in focus:
            assert method in spans
            result[method]=sum(b-a for a,b in spans[method])
            occupied.extend(spans[method])
        # Union avoids double-counting nested spans in the residual.
        covered=0;end=elapsed[3]
        for a,b in sorted(occupied):
            covered+=max(0,b-max(a,end));end=max(b,end)
        result['Outside the three timed methods']=result['Scene change to first draw']-covered
        assert result['Outside the three timed methods']>=0
    layout=item('LAYOUT');speech=item('SPEECH_STATUS')
    assert layout[3]==restore[0] and len(layout[2])==3 and speech[0]==speech[2] and speech[0],path
    identity=[restore[0],restore[2],layout,speech]
    if path.parent.parent.name=='production':
        toggles=[json.loads(l[11:]) for l in lines if l.startswith('AUTO_CLICK ')]
        assert len(toggles)==8
        assert all(row[0]==i and row[1]==row[2]==(i%2==0) and row[3]==restore[0] for i,row in enumerate(toggles)),path
        identity.append([row[:5] for row in toggles])
    return result,identity
def pairs(files,variant):
    values=[];identity=None
    for a,b in files:
        control,ci=read(a);candidate,vi=read(b)
        if identity is None:identity=ci
        assert ci==vi==identity
        values.append((control,candidate))
    print(variant,'pairs',len(values))
    for name in values[0][0]:
        rows=[(a[name],b[name]) for a,b in values]
        delta=[x-y for x,y in rows]
        print(name,*(round(median(z)/1000,3) for z in (*zip(*rows),delta)),sum(d>0 for d in delta))
def recorded():
    for host,folders,n in [('Linux',['linux','repeat'],16),('Windows',['windows'],12)]:
        files=[(f,f.with_name(f.name.replace('base-','three-'))) for folder in folders for f in sorted((previous/folder).glob('base-*.log'))]
        assert len(files)==n
        pairs(files,'Published '+host)
def experiment(folder):
    print('New experiment','production' if folder.parent.name=='production' else 'instrumented')
    for a,b in [('control','placebo'),('control','candidate'),('placebo','candidate')]:
        pairs([(folder/f'{a}-{i}.log',folder/f'{b}-{i}.log') for i in range(1,7)],a+' vs '+b)
    print('Within-block control variation and candidate relative to mean of controls (ms)')
    metrics=['Click to caption','Load dispatch','Scene change to first draw']
    if folder==root/'blocks':
        metrics.extend(['style.create_layout','style._attach_layout','art.refresh_art','Outside the three timed methods'])
    for key in metrics:
        noise=[];improvement=[];wins=0;losses=0
        for i in range(1,7):
            a,b,c=(read(folder/f'{v}-{i}.log')[0][key] for v in ('control','placebo','candidate'))
            noise.append(abs(a-b))
            improvement.append((a+b)/2-c)
            wins+=c<min(a,b);losses+=c>max(a,b)
        print(key,'median absolute gap between identical controls',round(median(noise)/1000,3),'median signed candidate saving',round(median(improvement)/1000,3),'faster than both',wins,'slower than both',losses)
if __name__=='__main__':
    recorded()
    if '--recorded-only' not in sys.argv:
        experiment(root/'blocks')
        experiment(root/'production'/'blocks')
