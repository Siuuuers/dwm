from pathlib import Path
import csv,json
from statistics import median
d=Path(__file__).resolve().parent
rows=[]
for platform,name in [('Linux','observations.json'),('Windows engine','engine.json'),('Windows accessibility','native.json')]:
    obs=json.loads((d/name).read_text())
    assert len(obs)==42
    for locale in ('en','ja'):
        selected=[r for r in obs if r['locale']==locale]
        assert len(selected)==21
        if platform=='Windows accessibility':
            assert {r['focus'] for r in selected}==({'Return'} if locale=='en' else {'戻る'})
            assert len({r['profile'] for r in selected})==1
            assert all(len(r['cycles'])==6 for r in selected)
            for r in selected:r['warm_reopen']=median(r['cycles'])
            metrics=['open','artwork','dialogue','back','reopen','warm_reopen']
        else:
            assert len({r['record_sha'] for r in selected})==1
            assert {r['reopen_focus'].split('/')[-1] for r in selected}=={'TitleReturn'}
            metrics=['dispatch','open','title_to_open','artwork','dialogue','back','reopen']
        for reference in ('base','row'):
            for metric in metrics:
                groups=[]
                for build in (reference,'tabs'):
                    samples=sorted((r for r in selected if r['build']==build),key=lambda r:r['pair'])
                    assert [r['pair'] for r in samples]==list(range(7))
                    groups.append([r[metric] for r in samples[1:]])
                before,after=groups
                delta=[y-x for x,y in zip(before,after)]
                rows.append([platform,locale,reference,metric,round(median(before),3),round(median(after),3),round(median(delta),3),sum(x<0 for x in delta),len(delta)])
with (d/'summary.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['platform','locale','reference','action','reference_ms','combined_ms','paired_median_change_ms','faster_pairs','pairs']);w.writerows(rows)
