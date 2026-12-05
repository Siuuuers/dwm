import csv
import json
import sys
from pathlib import Path
from statistics import median
from route import load

def records(path,key):
    return [json.loads(line.split(' ',1)[1]) for line in path.read_text().splitlines() if line.startswith(key+' ')]

def trial(path):
    language, state, metrics = load(path,durable=True)
    pixels=records(path,'LEAF')
    assert [leaf[0] for leaf in pixels]==(['Caption','SecondaryCaption'] if language=='dual' else ['Caption'])
    assert all(len(leaf[2])==64 for leaf in pixels)
    timeline,=records(path,'TIMELINE')
    scene,frame=next((t,f) for label,t,f in timeline if label=='scene.changed')
    end=next(t for label,t,f in timeline if label=='frame.drawn' and f==frame and t>=scene)
    metrics['Scene change to first draw']=end-scene
    loaded=records(path,'DWM_SAVE_LOAD_PROFILE')
    for label,scope in [('Prepare save restore','backup_prepare'),('Commit save restore','backup_commit')]:
        row,=[r for r in loaded if r.get('action')=='load' and r['scope']==scope]
        metrics[label]=row['elapsed_us']
    dispatch=next(t for event,t,_ in timeline if event=='load.dispatched')
    click=next(t for event,t,_ in timeline if event=='load.click')
    caption=next(t for event,t,_ in timeline if event=='caption.drawn')
    assert click<=dispatch<=scene<=end<=caption
    metrics.update({'Load click to dispatch':dispatch-click,'Dispatch to scene change':scene-dispatch,
                    'First scene draw to caption draw':caption-end})
    login,=records(path,'LOGIN')
    before_ready,pressed,ready,drawer,disabled=login
    _,title,load_click,drawn,_=records(path,'JOURNEY')[0]
    assert before_ready is True and disabled is False and title<=pressed<ready<=drawer<=load_click<drawn,path
    metrics.update({'Early login to drawn drawer':drawer-pressed,
                    'Early login to runtime ready':ready-pressed,
                    'Runtime ready to drawn drawer':drawer-ready,
                    'Early login to drawn caption':drawn-pressed})
    return language,state,pixels,metrics

def pairs(system):
    if system=='windows':
        for lang,index in [('en',1),('dual',2)]:
            for i in range(6):
                yield lang,lang,i,f'base-{i}-{index}.log',f'three-{i}-{index}.log'
    elif system=='linux':
        for i in range(12):
            lang='dual' if i%4 in (1,2) else 'en'
            yield lang,lang,i,f'{lang}-{i}-base.log',f'{lang}-{i}-three.log'
    else:
        raise ValueError(system)

def report(system):
    directory=Path(system)
    data=[]
    for mode,lang,i,control,candidate in pairs(system):
        left,right=directory/control,directory/candidate
        a,sa,pa,ma=trial(left)
        b,sb,pb,mb=trial(right)
        assert a==b==lang and sa==sb and pa==pb,(left,right,sa,sb,pa,pb)
        for metric in ma:
            data.append([mode,i,metric,ma[metric]/1000,mb[metric]/1000,(ma[metric]-mb[metric])/1000])
    with (directory/'paired.csv').open('w') as stream:
        out=csv.writer(stream)
        out.writerow(['mode','pair','metric','control_ms','candidate_ms','paired_saving_ms'])
        out.writerows(data)
    for lang in sorted(set(row[0] for row in data)):
        for metric in ['Early login to drawn drawer','Early login to runtime ready','Runtime ready to drawn drawer','Early login to drawn caption','Load to drawn caption','Load click to dispatch','Prepare save restore','Commit save restore','Scene change to first draw','First scene draw to caption draw','Engine start to drawn title','Engine start through restored caption','Auto click to drawn state']:
            group=[row for row in data if row[0]==lang and row[2]==metric]
            med=[median(row[ix] for row in group) for ix in (3,4,5)]
            print(system,lang,metric,*(round(value,2) for value in med),round(med[0]/med[1],3),sum(row[5]>0 for row in group),len(group))
if __name__=='__main__':
    for host in sys.argv[1:] or ['windows','linux']:
        report(host)
