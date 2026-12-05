import csv,json,math
from collections import defaultdict
from pathlib import Path
from statistics import median
root=Path(__file__).resolve().parent
d=root/'desktop'
groups=defaultdict(dict);samples=[];cache=[]
def rec(l,k):return [json.loads(x[len(k)+1:]) for x in l if x.startswith(k+' ')]
def surface(l):return [rec(l,k) for k in ['LAUNCHER','APP','OUTCOME']]
reference=surface((root/'reference.log').read_text().splitlines())
for host in ['linux','windows']:
    for trial in (d/'order.txt').read_text().splitlines():
        variant,i=trial.split('-');i=int(i)
        lines=(d/host/(trial+'.log')).read_text().splitlines()
        assert 'RUNTIME_AT_CLICK false' in lines and not any(x.startswith(('SCRIPT ERROR:', 'ERROR:')) for x in lines) and surface(lines)==reference
        def val(k):x,=rec(lines,k);return x
        def sample(k,value):
            groups[host,k][variant,i]=value;samples.append([host,variant,i,k,value])
        a,left,b,ev=val('PHASES');gaps=val('GAPS');assert b-a==sum(gaps)
        sample('click_to_caption_ms',(b-a)/1000)
        through=val('THROUGH_DESKTOP_US')/1000;sample('click_to_desktop_ms',through)
        sample('engine_uptime_at_desktop_ms',a/1000+through)
        title=[];attach=[];full=[];t=a
        for j,g in enumerate(gaps):
            e=t+g
            if j not in (0,len(gaps)-1):
                full.append(g)
                if t<=left<=e:title.append(g)
                mid=(t+e)/2
                key=next(k for s,k in reversed(ev) if s<=mid)
                if key.endswith('|4|false'):attach.append(g)
            t=e
        assert len(title)==1 and attach
        sample('dialogic_attachment_frame_ms',max(attach)/1000)
        sample('title_exit_frame_ms',title[0]/1000)
        sample('longest_frame_ms',max(full)/1000)
        sample('p95_ms',sorted(full)[math.ceil(len(full)*.95)-1]/1000)
        sample('frames_over_100ms',sum(x>100000 for x in full))
        for label,dispatch,draw in rec(lines,'TIMING'):sample(label+'_draw_ms',draw/1000)
        for path,ready in val('WARM').items():cache.append([host,variant,i,path,ready])
def write(name,labels,rows):
    with (root/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(labels.split());w.writerows(rows)
summary=[]
for (h,k),v in sorted(groups.items()):
    assert len(v)==18
    a=[v['base',i] for i in range(1,7)];b=[v['group',i] for i in range(1,7)];c=[v['desktop',i] for i in range(1,7)]
    diffs=[z-x for x,z in zip(a,c)]
    summary.append([h,k,median(a),median(b),median(c),median(diffs),sum(x<0 for x in diffs),sum(x==0 for x in diffs)])
write('desktop-samples.csv','host variant block metric value',samples)
write('desktop-summary.csv','host metric baseline attach_only gameplay_first paired_change_gameplay_first_vs_baseline faster_blocks equal_blocks',summary)
write('desktop-readiness.csv','host variant block path ready',cache)
