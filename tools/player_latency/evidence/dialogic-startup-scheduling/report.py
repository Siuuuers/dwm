import csv,json,sys,math
from pathlib import Path
from collections import defaultdict
from statistics import median
root=Path(__file__).resolve().parent
ref=Path(sys.argv[1])
def records(lines,k):return [json.loads(l[len(k)+1:]) for l in lines if l.startswith(k+' ')]
def state(lines):return [records(lines,k) for k in ('OUTCOME','LAUNCHER','APP')]
reference=state(ref.read_text().splitlines())
assert len(reference[2])==3 and len(reference[1][0][0])==6
def write(name,labels,rows):
    with (root/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(labels.split());w.writerows(rows)
samples=[];calls=[];intervals=[];groups=defaultdict(dict);orders={}
for cohort,folder in [('profile',root),('scheduling',root/'quiet'),('candidate',root/'new-account')]:
    for host in ['linux','windows']:
        for trial in (folder/'order.txt').read_text().splitlines():
            v,i=trial.split('-');i=int(i)
            lines=(folder/host/(trial+'.log')).read_text().splitlines()
            assert not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines) and state(lines)==reference and 'RUNTIME_AT_CLICK false' in lines
            def val(k):v,=records(lines,k);return v
            def sample(k,ms):
                groups[cohort,host,k][v,i]=ms;samples.append([cohort,host,v,i,k,ms])
            start,left,end,ev=val('PHASES')
            gaps=val('GAPS');assert sum(gaps)==end-start
            sample('click_to_drawn_caption_ms',(end-start)/1000)
            sample('engine_uptime_at_drawn_caption_ms',end/1000)
            sample('click_to_observed_ready_ms',(next(t for t,k in ev if k.endswith('|true'))-start)/1000)
            t=start;frames=[]
            for j,g in enumerate(gaps):
                if j not in (0,len(gaps)-1):frames.append((t,t+g))
                t+=g
            title,= [(s,e) for s,e in frames if s<=left<=e]
            sample('title_exit_frame_ms',(title[1]-title[0])/1000)
            dur=sorted(e-s for s,e in frames);sample('longest_frame_ms',dur[-1]/1000)
            sample('p95_ms',dur[math.ceil(.95*len(dur))-1]/1000)
            for cut in [1000/30,50,100]:sample('frames_over_'+str(round(cut))+'ms',sum(x>cut*1000 for x in dur))
            # The process-frame signal is sampled just before the loader advances.
            spans=[(s,t,k) for (s,k),(t,_) in zip(ev,ev[1:]+[[end,'']]) if k.split('|')[2:] == ['4','false']]
            assert spans
            cov=[]
            for s,e in frames:
                if any(s<z and e>a for a,z,_ in spans):
                    mid=(s+e)/2
                    if any(a<=mid<z for a,z,_ in spans):cov.append((s,e))
            assert cov
            nodegap=max((e-s for s,e in cov))/1000
            sample('four_owners_longest_frame_ms',nodegap)
            intervals.append([cohort,host,v,i,'|'.join(dict.fromkeys(k.split('|')[1] or '(idle)' for _,_,k in spans)),nodegap])
            for name,dispatch,draw in records(lines,'TIMING'):sample(name+'_draw_ms',draw/1000)
            if cohort=='candidate':continue
            trace=val('ATTACH_TRACE');cost=val('SCRIPT_COST')
            if not trace:assert cohort=='profile' and v=='base' and not cost;continue
            times=dict(trace)
            assert any(s<=trace[0][1]<=trace[-1][1]<=e for s,e in cov)
            sample('dialogic_ready_ms',(times['done']-times['collect'])/1000)
            sample('discover_indexers_ms',(times['install']-times['indexers'])/1000)
            sample('event_cache_ms',(times['ending']-times['event_cache'])/1000)
            for key in ['util','res']:
                rows=[x for x in cost if x[0]==key];assert len(rows)==(27 if key=='util' else 22)
                seq=[x[1] for x in rows];assert len(seq)==len(set(seq))
                # Filesystem enumeration order may differ between checkout and PCK.
                assert orders.setdefault((host,key),seq)==seq
                sample(key+'_load_ms',sum(x[2] for x in rows)/1000)
                sample(key+'_construct_ms',sum(x[3] for x in rows)/1000)
                sample(key+'_first_load_ms',rows[0][2]/1000)
                for n,(_,path,load,create) in enumerate(rows):
                    calls.append([cohort,host,v,i,key,n+1,path,load/1000,create/1000])
summary=[]
for (cohort,host,k),v in sorted(groups.items()):
    n=12 if cohort=='candidate' else 6
    b=[v['group',i] for i in range(1,n+1)]
    if ('base',1) not in v:summary.append([cohort,host,k,None,median(b),None,None,None,n]);continue
    a=[v['base',i] for i in range(1,n+1)];d=[y-x for x,y in zip(a,b)]
    summary.append([cohort,host,k,median(a),median(b),median(d),sum(x<0 for x in d),sum(x==0 for x in d),n])
write('per-script.csv','cohort host variant pair type ordinal path load_ms construct_ms',calls)
write('runtime-attachment.csv','cohort host variant pair active_request_during_four_owners longest_frame_ms',intervals)
write('samples.csv','cohort host variant pair metric value',samples)
write('summary.csv','cohort host metric control_median candidate_median paired_change lower_pairs equal_pairs pairs',summary)
