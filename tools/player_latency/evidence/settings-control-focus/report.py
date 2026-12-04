from pathlib import Path
import csv,json
from statistics import median
root=Path(__file__).resolve().parent
metrics=[]; visual=[]; owners=[]; observations=0
def read(text,label):
    return [json.loads(s.partition(' ')[2]) for s in text.splitlines() if s.startswith(label+' ')]
for platform,folder in [('Linux',root),('Windows',root/'windows/raw'),('Linux-large',root/'large')]:
    for profile in (('large',) if platform=='Linux-large' else ('en','dual')):
        reference=None; samples={}; hashes={}; categories={}
        for variant in ('base','trial'):
            samples[variant]=[]
            for pair in range(1,5):
                name='candidate' if platform=='Windows' and variant=='trial' else variant
                path=folder/f'{profile}-{name}-{pair}.log'
                s=path.read_text(encoding='utf-8-sig')
                assert 'Verified original manual slot bytes' in s
                if profile=='large':assert 'CONFIRMED_LARGE_PROFILE' in s
                opened,=read(s,'SETTING_OPEN'); cats=read(s,'CATEGORY'); rows=read(s,'FOCUS_MOVE')
                assert opened['line']=='line.Day7.untouched.impulse.004' and [r[0] for r in cats]==list(range(14))
                facts=[]; groups={}
                for step,cat,dispatch,frame,*_ in cats:
                    for key in [('all','select'),(cat,'select')]:
                        groups.setdefault(key,[]).append([dispatch/1000,frame/1000])
                for step,cat,enter,dispatch,frame,node,label,desc,scroll,rail,pixels in rows:
                    assert cats[step][1]==cat and len(pixels)==64 and frame>=dispatch>0
                    kind='return' if not enter else ('unavailable' if node.startswith('RailScroll/') else 'enter')
                    assert not (kind=='return' and not node.startswith('RailScroll/'))
                    facts.append((step,cat,kind,node,label,desc,scroll,rail))
                    for key in [('all',kind),(cat,kind)]:
                        groups.setdefault(key,[]).append([dispatch/1000,frame/1000])
                    hashes.setdefault((step,kind,variant),set()).add(pixels)
                    categories[(step,kind)]=cat
                for step in range(14):
                    seq=[r[2] for r in facts if r[0]==step]
                    assert seq in (['enter','return'],['unavailable']), (path,step,seq)
                if reference is None:reference=facts
                assert facts==reference,(path,[(a,b) for a,b in zip(facts,reference) if a!=b][:2])
                observations+=len(facts)
                samples[variant].append({k:[median(c) for c in zip(*v)] for k,v in groups.items()})
        for (step,kind),cat in categories.items():
            a,b=(hashes[(step,kind,v)] for v in ('base','trial'))
            visual.append([platform,profile,step,cat,kind,len(a),len(b),len(b-a),','.join(sorted(a)),','.join(sorted(b))])
        for _,cat,kind,node,label,desc,scroll,rail in reference[:len(reference)//2]:
            owners.append([platform,profile,cat,kind,node,label,desc,scroll,rail])
        for k in groups:
            line=[platform,profile,*k]
            for col in range(2):
                aa,bb=([r[k][col] for r in samples[v]] for v in ('base','trial'))
                line.extend([round(median(aa),3),round(median(bb),3),sum(y<x for x,y in zip(aa,bb))])
            metrics.append(line)
            if k[0]=='all':print(*line)
for file,header,data in [('timings.csv','platform profile category move base_dispatch_ms draft_dispatch_ms faster_dispatch_pairs base_frame_ms draft_frame_ms faster_frame_pairs',metrics),('pixels.csv','platform profile step category move baseline_images draft_images additional_images baseline_sha256 draft_sha256',visual),('focus.csv','platform profile category move focus_path explicit_name explicit_description sheet_scroll rail_scroll',owners)]:
    with (root/file).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(header.split());w.writerows(data)
print('Verified',observations,'key actions including unavailable-control attempts.')
