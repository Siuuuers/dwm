import csv,json,statistics
from pathlib import Path
r=Path(__file__).resolve().parent;ref=None
with (r/'linux-screen.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['revision','processes','endpoint','median_ms','min_ms','max_ms'])
    for rev in ('parent','lazy'):
        group={}
        paths=list(r.glob('linux-*-'+rev+'.json'));assert len(paths)==4
        for p in paths:
            v=json.loads(p.read_text());sig=(v['state'],v['pixels'],*v['rules_0'][2:])
            assert v['rules_0'][2:]==v['rules_1'][2:] and not v['cached'] and v['retouch'] and v['rules_cached']==(rev=='parent')
            if ref is None:ref=sig
            assert ref==sig,p
            for k,n in [('load',v['load_us']),('open_frame',v['open_draw_us']),('first_rules',v['rules_0'][0]),('first_rules_frame',v['rules_0'][1]),('repeat_rules_frame',v['rules_1'][1]),('board_plus_first_rules_frames',v['open_draw_us']+v['rules_0'][1])]:
                group.setdefault(k,[]).append(n/1000)
        for k,vals in group.items():w.writerow([rev,len(vals),k,round(statistics.median(vals),3),min(vals),max(vals)])
