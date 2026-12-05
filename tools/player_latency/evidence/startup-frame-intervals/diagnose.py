import csv,json,math,sys
from collections import defaultdict
from pathlib import Path
from statistics import median

root=Path(__file__).resolve().parent
previous=Path(sys.argv[1])
def rec(lines,k):return [json.loads(l[len(k)+1:]) for l in lines if l.startswith(k+' ')]
def state(lines):return [rec(lines,k) for k in ('LAUNCHER','APP','OUTCOME')]
reference=state((previous/'linux/base-1.log').read_text().splitlines())
samples=[]
windows=[]
stage_sums=defaultdict(list)
groups=defaultdict(dict)
stage_names=['collect','indexers','install','post_install','clear','event_cache','ending','done']
for cohort,folder in [('attach',root),('transition',root/'transition'),('layout',root/'layout')]:
    for host in ['linux','windows']:
        for trial in (folder/'order.txt').read_text().splitlines():
            v,i=trial.split('-'); i=int(i)
            lines=(folder/host/(trial+'.log')).read_text().splitlines()
            assert not any(l.startswith(('ERROR:', 'SCRIPT ERROR:')) for l in lines) and state(lines)==reference
            assert 'RUNTIME_AT_CLICK false' in lines
            def val(key):x,=rec(lines,key);return x
            def sample(k,ms):
                groups[cohort,host,k][v,i]=ms
                samples.append([cohort,host,v,i,k,ms])
            a,left,b,ev=val('PHASES');gaps=val('GAPS');assert sum(gaps)==b-a
            t=a;full=[]
            for j,g in enumerate(gaps):
                if j not in (0,len(gaps)-1):full.append((t,t+g))
                t+=g
            start,stop=next((s,e) for s,e in full if s<=left<=e)
            sample('click_to_drawn_caption_ms',(b-a)/1000)
            sample('engine_uptime_at_caption_ms',b/1000)
            sample('title_exit_frame_ms',(stop-start)/1000)
            ordered=sorted((e-s for s,e in full),reverse=True)
            sample('max_frame_ms',ordered[0]/1000)
            sample('p95_ms',ordered[len(ordered)-math.ceil(len(ordered)*.95)]/1000)
            for cut in (1000/30,50,100,200):
                sample('frames_over_'+str(round(cut))+'ms',sum(d>cut*1000 for d in ordered))
            if cohort=='layout':
                for label,dispatch,draw in rec(lines,'TIMING'):sample(label+'_draw_ms',draw/1000)
                continue
            spans=val('ATTACH_TRACE')
            if v=='base':assert not spans;continue
            assert [x[0] for x in spans]==stage_names
            s0,s1=spans[0][1],spans[-1][1]
            inside=[(s,e) for s,e in full if s<=s0<=s1<=e]
            assert len(inside)==1
            stage_sums[cohort,host,'Dialogic ready'].append((s1-s0)/1000)
            stage_sums[cohort,host,'Frame containing Dialogic ready'].append((inside[0][1]-inside[0][0])/1000)
            for (label,s),(_,e) in zip(spans,spans[1:]):
                stage_sums[cohort,host,label].append((e-s)/1000)
            if cohort!='transition':continue
            marks=val('MARKS')
            assert marks[0]==['input',a] and marks[-1]==['drawn',b]
            cuts=defaultdict(int)
            for (label,s),(_,e) in zip(marks,marks[1:]):
                assert s<=e
                cuts[label]+=max(0,min(e,stop)-max(s,start))
            assert sum(cuts.values())==stop-start
            for label,us in cuts.items():
                if label.startswith(('layer_','instantiate_','add_')):label=label.split('_')[0]+'_layer'
                windows.append([host,i,label,us/1000])
def write(name,cols,rows):
    with (root/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(cols.split());w.writerows(rows)
write('experiment-samples.csv','cohort host variant pair metric value',samples)
results=[]
for (cohort,h,k),v in groups.items():
    n=len(v)//2
    a=[v['base',i] for i in range(1,n+1)];b=[v['group',i] for i in range(1,n+1)];d=[y-x for x,y in zip(a,b)]
    results.append([cohort,h,k,median(a),median(b),median(d),sum(x<0 for x in d),sum(x==0 for x in d),n])
write('experiment-summary.csv','cohort host metric baseline_median candidate_median paired_change smaller_pairs equal_pairs pairs',results)
write('attach-summary.csv','cohort host stage min_ms median_ms max_ms samples',[[*k,min(v),median(v),max(v),len(v)] for k,v in sorted(stage_sums.items())])
write('transition-intervals.csv','host process preceding_marker overlap_ms',windows)
within=defaultdict(lambda: defaultdict(float))
for h,i,k,ms in windows:within[h,k][i]+=ms
write('transition-summary.csv','host preceding_marker median_ms min_ms max_ms',[[h,k,median(v.values()),min(v.values()),max(v.values())] for (h,k),v in sorted(within.items())])
