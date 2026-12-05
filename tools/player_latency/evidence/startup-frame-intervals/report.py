from collections import Counter,defaultdict
from pathlib import Path
from statistics import median
from bisect import bisect_right
import sys,json,csv,math
root=Path(__file__).resolve().parent
raw=Path(sys.argv[1])
def write(name,cols,rows):
    with (root/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(cols.split());w.writerows(rows)
def read(lines,tag):
    v,=[json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
    return v
frames=[];trials=[];phases=[];ranks=[];groups=defaultdict(dict)
for dataset,folder in [('linux',raw/'linux'),('windows',raw/'windows'),('pack',raw/'pack/windows')]:
    for pair in range(1,13):
        lengths={}
        metricset={}
        for variant in ['base','group']:
            p=folder/f'{variant}-{pair}.log';lines=p.read_text().splitlines()
            assert not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines)
            start,left,end,ev=read(lines,'PHASES')
            gaps=read(lines,'GAPS')
            assert sum(gaps)==end-start
            positions=[e[0] for e in ev]
            t=start; rows=[]
            for j,g in enumerate(gaps):
                stop=t+g
                if j not in (0,len(gaps)-1):
                    mid=(t+stop)/2
                    idx=max(0,bisect_right(positions,mid)-1)
                    phase,req,owners,ready=ev[idx][1].split('|')
                    if t<=left<=stop: region='title exit'
                    elif ready=='true': region='after title exit' if t>left else 'ready before title exit'
                    elif req.startswith('res://scripts/application/restore/'):region='participant request active'
                    elif phase=='wiring': region='bootstrap wiring'
                    elif owners=='4': region='four owners attached'
                    else: region='other runtime loading'
                    rows.append((g,region));frames.append([dataset,pair,variant,j,g/1000,(t-start)/1000,region,phase,req,owners])
                t=stop
            assert t==end
            ordered=sorted((g for g,_ in rows), reverse=True);n=len(rows);k=n-math.ceil(.95*n)+1
            lengths[variant]=(k,ordered)
            summary={'full_frames':n,'p95_rank_from_largest':k,'p95_ms':ordered[k-1]/1000,'fifth_ms':ordered[4]/1000,'sixth_ms':ordered[5]/1000,'max_ms':ordered[0]/1000}
            for thresh in [25,1000/30,50,100,200]:
                label=str(round(thresh)); summary['over_'+label]=sum(g/1000>thresh for g,_ in rows)
            for region in ['title exit','after title exit','ready before title exit','participant request active','bootstrap wiring','four owners attached','other runtime loading']:
                x=[g for g,k in rows if k==region]
                phases.append([dataset,pair,variant,region,len(x),max(x,default=0)/1000,sum(g>100000 for g in x),sum(g>1000000/30 for g in x)])
            for m,v in summary.items():
                groups[dataset,m][variant,pair]=v;trials.append([dataset,pair,variant,m,v])
        a,orig=lengths['base'];b,draft=lengths['group']
        ranks.append([dataset,pair,a,b,orig[a-1]/1000,draft[b-1]/1000,draft[a-1]/1000])
        groups[dataset,'group_p95_using_baseline_rank_ms']['base',pair]=orig[a-1]/1000
        groups[dataset,'group_p95_using_baseline_rank_ms']['group',pair]=draft[a-1]/1000
summary=[]
for (ds,m),v in groups.items():
    a=[v['base',i] for i in range(1,13)];b=[v['group',i] for i in range(1,13)]
    delta=[y-x for x,y in zip(a,b)]
    summary.append([ds,m,median(a),median(b),median(delta),sum(x>0 for x in delta),sum(x==0 for x in delta),sum(x<0 for x in delta)])
write('frames.csv','dataset pair variant frame gap_ms start_after_click_ms region phase active_request owners',frames)
write('per-process.csv','dataset pair variant metric value',trials)
write('regions.csv','dataset pair variant region intervals max_ms over_100ms over_33ms',phases)
write('percentile-ranks.csv','dataset pair baseline_rank grouped_rank baseline_p95_ms grouped_p95_ms grouped_at_baseline_rank_ms',ranks)
write('summary.csv','dataset metric baseline_median grouped_median median_paired_delta larger_pairs equal_pairs smaller_pairs',summary)
