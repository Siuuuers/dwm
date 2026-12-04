import csv,json,re,statistics,math
from collections import defaultdict
from pathlib import Path
r=Path(__file__).resolve().parent
def write(path,header,rows):
    with (r/path).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(header);w.writerows(rows)
def extract(s,marker):
    return [l.split(marker,1)[1] for l in s.splitlines() if marker in l]
def main():
    process=[];samples=[];states=[];groups=defaultdict(list);common=None
    order='1-base 2-parent 3-draft 4-draft 5-base 6-parent 7-parent 8-draft 9-base'.split()
    for host,folder,trials in [('linux',r,order),('windows',r/'windows',order[:6])]:
        ref=None
        for trial in trials:
            txt=(folder/(trial+'.log')).read_text(encoding='utf-8-sig')
            assert 'All tests passed!' in txt,trial
            refresh=[json.loads(l) for l in extract(txt,'SCENE_REFRESH ')]
            draws=[list(map(int,l.split())) for l in extract(txt,'SCENE_DRAW ')]
            dispatch=[list(map(int,l.split())) for l in extract(txt,'SCENE_PRESS ')]
            digests=extract(txt,'SCENE_STATE ')
            keys=[i for i,t in draws]
            assert keys==[i for i,t in dispatch] and len(keys)==len(digests)==51,(trial,len(keys))
            signature=(keys,[v[:4] for v in refresh],digests)
            if ref is None:ref=signature
            assert signature==ref,(host,trial,[a==b for a,b in zip(signature,ref)])
            cross=(keys,[v[:4] for v in refresh],digests[-1])
            if common is None:common=cross
            assert cross==common,(host,trial,'cross-host moves, phases or terminal board differ')
            assert len(refresh)==53 and refresh[0][:4]==['never_started',0,True,False]
            assert refresh[-1][:4]==['terminal',50,False,False]
            metrics=defaultdict(list)
            def put(name,index,value):
                ms=value/1000;metrics[name].append(ms);samples.append([host,trial,name,index,ms])
            for n,(_,_,changed,_,pull,pre,installation,total) in enumerate(refresh):
                if changed: put('initial_refresh',n,total);continue
                put('same_host_refresh',n,total);put('owner_pull',n,pull)
            for n,((idx,d),(idx2,t),digest) in enumerate(zip(draws,dispatch,digests)):
                put('press_to_draw',n,d);put('press_dispatch',n,t)
                states.append([host,trial,n,idx,digest])
            for name,vals in metrics.items():
                med=statistics.median(vals);p95=sorted(vals)[math.ceil(len(vals)*.95)-1]
                process.append([host,trial,name,len(vals),round(med,4),round(p95,4)])
                groups[host,name,trial.split('-')[1]].append((med,p95))
    write('actions.csv',['platform','process','press','cell','public_or_terminal_state'],states)
    write('samples.csv',['platform','process','endpoint','event','milliseconds'],samples)
    write('processes.csv',['platform','process','endpoint','samples','median_ms','p95_ms'],process)
    aggregate=[]
    for host in ('linux','windows'):
        for name in ('same_host_refresh','press_dispatch','press_to_draw','initial_refresh','owner_pull'):
            cohorts=[groups[host,name,rev] for rev in ('base','parent','draft')]
            aggregate.append([host,name,*[round(statistics.median(v[i] for v in cohort),3) for i in (0,1) for cohort in cohorts]])
    write('results.csv',['platform','endpoint','original_median','parent_median','draft_median','original_p95','parent_p95','draft_p95'],aggregate)
if __name__=='__main__':main()
