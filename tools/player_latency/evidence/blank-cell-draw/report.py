import csv,json,statistics
from pathlib import Path
r=Path(__file__).resolve().parent
groups={};digest=None;rows=[]
for path in sorted(r.glob('*-*.json')):
    v=json.loads(path.read_text())
    name,rev=path.stem.split('-')
    sig=(v['state'],v['pixels'],*v['rules_0'][2:])
    if digest is None:digest=sig
    assert sig==digest and v['rules_0'][2:]==v['rules_1'][2:] and v['redraw_pixels']==v['pixels'],path
    assert not v['cached'] and v['retouch'] and len(v['redraw_us'])==40
    metrics={'load':v['load_us'],'construct':v['create_us'],'present':v['present_us'],'waiting_for_draw':v['open_draw_us']-v['load_us']-v['create_us']-v['present_us'],'first_board':v['open_draw_us'],'repaint':statistics.median(v['redraw_us'])}
    mode='ordinary'
    if name.startswith('cpu'):
        mode='instrumented'
        assert len(v['cpu_us'])==40 and set(v['draw_calls'])=={324},(path,set(v['draw_calls']))
        metrics['draw_scripts']=statistics.median(v['cpu_us'])
    for key,val in metrics.items():
        rows.append([path.stem,mode,rev,key,val/1000])
        groups.setdefault((mode,rev,key),[]).append(val/1000)
with (r/'samples.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['process','mode','revision','endpoint','ms']);w.writerows(rows)
with (r/'results.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['mode','revision','endpoint','processes','median_ms','min_ms','max_ms'])
    for key,values in sorted(groups.items()):
        assert len(values)==4
        w.writerow([*key,len(values),round(statistics.median(values),3),round(min(values),3),round(max(values),3)])
