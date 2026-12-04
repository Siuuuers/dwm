import csv
import json
from pathlib import Path
from statistics import median
root=Path(__file__).resolve().parent
meta={}
pixel_sets={}
rows=[]
for series,folder in [('linux-672',root),('linux-rail',root/'rail'),('windows-672',root/'windows/raw')]:
    windows=series.startswith('windows')
    for locale in ('en','dual'):
        data={}
        for variant in ('base','trial'):
            runs=[]
            for pair in range(1,5):
                name='candidate' if variant=='trial' and windows else variant
                f=folder/f'{locale}-{name}-{pair}.log'
                text=f.read_text(encoding='utf-8-sig')
                assert 'Verified original manual slot bytes' in text, f
                def records(prefix):
                    return [json.loads(s.partition(' ')[2]) for s in text.splitlines() if s.startswith(prefix+' ')]
                opened,=records('SETTING_OPEN')
                items=records('CATEGORY')
                assert [r[0] for r in items]==list(range(14)), f
                assert opened['line']=='line.Day7.untouched.impulse.004' and len(opened['categories'])==7
                groups={}
                for r in items:
                    step,cat,dispatch,draw,changed,focus,labels,heading,rect,pixels=r
                    assert changed==(0 if series=='linux-rail' and variant=='trial' else 7) and draw>=dispatch>0, (f,r)
                    assert len(pixels)==64 and len(labels)==7 and heading and focus==cat.capitalize()+'Category'
                    key=(windows,locale,step)
                    facts=[cat,focus,labels,heading,rect]
                    pixel_sets.setdefault((series,locale,step,variant),set()).add(pixels)
                    if key not in meta:meta[key]=facts
                    assert meta[key]==facts,(f,step,meta[key],facts)
                    for k in ('all',cat):
                        groups.setdefault(k,[]).append((dispatch/1000,draw/1000))
                metrics={k:[median(t) for t in zip(*a)] for k,a in groups.items()}
                metrics['open']=[opened['dispatch']/1000,opened['draw']/1000]
                runs.append(metrics)
            data[variant]=runs
        for k in runs[0]:
            control=data['base'];draft=data['trial']
            row=[series,locale,k]
            for i in range(2):
                row.extend([round(median(x[k][i] for x in control),3),round(median(x[k][i] for x in draft),3),sum(b[k][i]<a[k][i] for a,b in zip(control,draft))])
            rows.append(row)
            if k in ('open','all'):print(*row)
with (root/'timings.csv').open('w',newline='') as f:
    writer=csv.writer(f);writer.writerow(['series','profile','category','baseline_dispatch_ms','draft_dispatch_ms','dispatch_faster_pairs','baseline_frame_ms','draft_frame_ms','frame_faster_pairs']);writer.writerows(rows)
print('Category order, keyboard focus, localized headings, crop dimensions and accessible rail names match at all fourteen stages within each platform and profile.')
with (root/'pixels.csv').open('w',newline='') as f:
    writer=csv.writer(f);writer.writerow(['series','profile','step','baseline_sha256','candidate_sha256','candidate_hashes_outside_all_platform_baselines'])
    for (series,locale,step,v),values in pixel_sets.items():
        if v!='trial':continue
        baseline=pixel_sets[(series,locale,step,'base')]
        baselines=set().union(*(x for (s,l,t,b),x in pixel_sets.items() if s.startswith('windows')==series.startswith('windows') and (l,t,b)==(locale,step,'base')))
        writer.writerow([series,locale,step,' '.join(sorted(baseline)),' '.join(sorted(values)),' '.join(sorted(values-baselines))])
