from pathlib import Path
import json,statistics,re
root=Path(__file__).resolve().parent
def paired(label,pairs):
    a,b=zip(*pairs)
    delta=[x-y for x,y in pairs]
    print(label,'base/candidate/paired saving (ms)',*[round(statistics.median(v)/1000,3) for v in (a,b,delta)],'faster',sum(d>0 for d in delta),'/',len(delta))

def route(folder,n):
    logs=sorted(folder.glob('base-*.log'))
    assert len(logs)==n
    durations=[];dispatch=[];expected=None
    for f in logs:
        pair=[];dp=[]
        for path in (f,f.with_name(f.name.replace('base-','three-'))):
            lines=path.read_text().splitlines()
            assert 'ROUTE_DONE' in lines and not any(l.startswith('SCRIPT ERROR') for l in lines),path
            if folder.name in ('linux','repeat'): assert 'Verified original manual slot bytes' in lines
            def rows(tag):return [json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
            restore,=rows('RESTORE')
            assert restore[0]=='line.Day7.untouched.impulse.004'
            tog=rows('AUTO_CLICK')
            assert len(tog)==8 and all(r[1]==r[2]==(i%2==0) and r[0]==i and r[3]==restore[0] for i,r in enumerate(tog))
            status,=rows('SPEECH_STATUS'); assert status[0]==status[2] and status[0]
            layout,=rows('LAYOUT');assert len(layout[2])==3 and layout[3]==restore[0]
            state=[restore[0],restore[2],layout,status,[r[:5] for r in tog]]
            if expected is None:expected=state
            assert expected==state,path
            pair.append(restore[1]);marks,=rows('TIMELINE');t={k:v for k,v,_ in marks}
            dp.append(t['load.dispatched']-t['load.click'])
        durations.append(pair);dispatch.append(dp)
    paired(folder.name+' Click to first drawn caption',durations)
    paired(folder.name+' Load dispatch',dispatch)
    paired(folder.name+' Dispatch end to first drawn caption',[(a-c,b-d) for (a,b),(c,d) in zip(durations,dispatch)])
    return durations,dispatch,expected

route(root/'pairs'/'linux',8)
route(root/'pairs'/'windows',12)
