import csv,json,math,re,statistics
from pathlib import Path
from collections import defaultdict
root=Path(__file__).resolve().parent
def grab(text,prefix):
    return [x[x.index(prefix):].strip() for x in text.splitlines() if prefix in x]
def rows(file):
    text=file.read_text(encoding='utf-8-sig')
    assert 'All tests passed!' in text,file
    layout=grab(text,'ROUND_LAYOUT ')
    states=grab(text,'ROUND_STATE ')
    pixels=grab(text,'ROUND_PIXELS ')
    times=defaultdict(dict)
    for line in grab(text,'ROUND_DISPATCH ')+grab(text,'ROUND_DRAW '):
        what,tag,*nums=line.split()
        key=tuple(json.loads(tag));assert what not in times[key]
        times[key][what]=[int(i) for i in nums]
    assert len(times)==240 and len(layout)==2,(file,len(times),len(layout))
    assert all(set(v)=={'ROUND_DRAW','ROUND_DISPATCH'} for v in times.values())
    return layout,states,pixels,times
def write(file,header,lines):
    with (root/file).open('w',newline='') as out:
        w=csv.writer(out);w.writerow(header);w.writerows(lines)
def report():
    samples=[];summary=[];phases=[];checks=[];tails=[]
    overall=None
    for platform,folder in [('linux','measure'),('windows','windows')]:
        byrev=defaultdict(list);p95_byrev=defaultdict(list);ref=None
        launches=['1-base','2-parent','3-draft','4-draft','5-base','6-parent']
        if platform=='linux': launches+=['7-parent','8-draft','9-base','10-base','11-draft','12-parent']
        for trial in launches:
            file=root/folder/(trial+'.log')
            layout,state,pixels,times=rows(file)
            assert len(state)==120 and len(pixels)>=5,(file,len(state),len(pixels))
            sig=(layout,state,pixels,list(times))
            if ref is None: ref=sig
            assert ref==sig, (file, [name for name,a,b in zip(('layouts','state','pixels','events'),ref,sig) if a!=b])
            common=(layout,list(times))
            if overall is None: overall=common
            assert overall==common,(file,'cross-platform input differs')
            checks.append([platform,trial,len(state),len(pixels),len(times)])
            for key,rec in times.items():
                for kind in ('ROUND_DRAW','ROUND_DISPATCH'):
                    val=rec[kind][0]/1000
                    samples.append([platform,trial,*key,kind,val])
            for pressed in (0,1):
                for kind in ('ROUND_DRAW','ROUND_DISPATCH'):
                    vals=[v[kind][0]/1000 for k,v in times.items() if k[-1]==pressed]
                    p50=statistics.median(vals)
                    byrev[trial.split('-')[1],pressed,kind].append(p50)
                    p95=sorted(vals)[math.ceil(len(vals)*0.95)-1]
                    p95_byrev[trial.split('-')[1],pressed,kind].append(p95)
                    phases.append([platform,trial,pressed,kind,p50,p95,max(vals)])
        for pressed in (0,1):
            for kind in ('ROUND_DRAW','ROUND_DISPATCH'):
                base,parent,draft=(statistics.median(byrev[rev,pressed,kind]) for rev in ('base','parent','draft'))
                tails.append([platform,'press' if pressed else 'release',kind.removeprefix('ROUND_').lower(),*[round(statistics.median(p95_byrev[rev,pressed,kind]),3) for rev in ('base','parent','draft')]])
                summary.append([platform,'press' if pressed else 'release',kind.removeprefix('ROUND_').lower(),*[round(x,3) for x in (base,parent,draft,base/draft,parent/draft)]])
    write('p95.csv',['platform','input','endpoint','baseline_ms','pr717_ms','draft_ms'],tails)
    write('samples.csv',['platform','trial','round','step','cell','pressed','endpoint','ms'],samples)
    write('processes.csv',['platform','trial','pressed','endpoint','median_ms','p95_ms','max_ms'],phases)
    write('checks.csv',['platform','trial','public_states','pixel_samples','events'],checks)
    write('medians.csv',['platform','input','endpoint','baseline_ms','pr717_ms','draft_ms','baseline_speedup','parent_speedup'],summary)
if __name__=='__main__': report()
