import csv,json
from pathlib import Path
from statistics import median

directory=Path(__file__).resolve().parent
summary=[]
def compare(rows, observer, case, loc):
    group=[r for r in rows if r['locale']==loc]
    if observer!='native':
        assert len({r['record_sha'] for r in group})==1
        for r in group:
            assert str(r['runtime_at_open']).lower()==str(case=='archive' or r['build']=='base').lower()
    else:
        assert len({r['profile'] for r in group})==1
        assert all(r['focus']=={'en':'Return','ja':'戻る'}[loc] and len(r['cycles'])==6 for r in group)
    for r in group:
        r['launch_gallery']=float(r['title_ms'])+float(r.get('title_to_open',r['open']))
    for action in ['title_ms','open','launch_gallery','artwork','dialogue','back','reopen']:
        times={}
        for name in ('base','candidate'):
            trials=sorted((r for r in group if r['build']==name),key=lambda r:int(r['pair']))
            assert [int(r['pair']) for r in trials]==list(range(5))
            times[name]=[float(r[action]) for r in trials[1:]]
        first,second=times.values()
        delta=[b-a for a,b in zip(first,second)]
        summary.append([observer,case,loc,action,round(median(first),2),round(median(second),2),
                        round(median(first)/median(second),3),round(median(delta),2),sum(v<0 for v in delta)])
with (directory/'trials.csv').open() as f:linux=list(csv.DictReader(f))
assert len(linux)==30
for case,loc in [('empty','en'),('empty','ja'),('archive','en')]:
    compare([r for r in linux if r['profile']==case],'linux',case,loc)
for observer in ('engine','native'):
    for case in ('empty','archive'):
        path=directory/f'windows-{observer}-{case}.json'
        if not path.exists():continue
        rows=json.loads(path.read_text())
        assert len(rows)==20
        for r in rows:
            if r['build']=='draft':r['build']='candidate'
        for loc in ['en','ja']:compare(rows,observer,case,loc)
with (directory/'summary.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow('observer profile locale action baseline_ms candidate_ms speedup paired_delta_ms faster_of_four'.split());w.writerows(summary)
