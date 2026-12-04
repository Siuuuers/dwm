from pathlib import Path
import csv,json,re,statistics
from collections import defaultdict
r=Path(__file__).resolve().parent
reference=None
times=defaultdict(list)
layout_by_trial={}
with (r/'samples.csv').open('w',newline='') as out:
    w=csv.writer(out);w.writerow(['trial','round','step','cell','dispatch_us','first_draw_us'])
    for trial in ('1-base','2-draft','3-draft','4-base'):
        text=(r/(trial+'.log')).read_text()
        assert 'All tests passed!' in text
        layouts=tuple(re.findall(r'ROUND_LAYOUT (\d+) ([a-f0-9]+)',text))
        actions=defaultdict(dict)
        for kind,arg,time in re.findall(r'ROUND_(DRAW|DISPATCH) (\[[^\]]+\]) (\d+)',text):
            key=tuple(json.loads(arg));assert kind not in actions[key];actions[key][kind]=int(time)
        assert len(layouts)==2 and len(actions)>25
        assert all(set(v)=={'DRAW','DISPATCH'} for v in actions.values())
        signature=(layouts,tuple(actions))
        layout_by_trial[trial]=signature
        for (ordinal,step,cell),v in actions.items():w.writerow([trial,ordinal,step,cell,v['DISPATCH'],v['DRAW']])
        for kind in ('DRAW','DISPATCH'):
            values=[v[kind]/1000 for v in actions.values()]
            times[trial.split('-')[1],kind].append(statistics.median(values))
        print(trial,'moves',len(actions),'layouts',layouts)
assert all(v==next(iter(layout_by_trial.values())) for v in layout_by_trial.values()), 'Board layouts or cell sequences differ. Timings are unmatched.'
for key,medians in times.items():
    print(*key,'process medians',medians,'median',statistics.median(medians))
