from pathlib import Path
import statistics,csv
r=Path(__file__).resolve().parents[1]
ref=None;by={}
with (r/'mark-samples.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['process','action','cell','dispatch_ms','next_draw_ms'])
    for trial in '1-base 2-parent 3-draft 4-draft 5-base 6-parent'.split():
        txt=(r/f'mark-{trial}.log').read_text()
        assert 'All tests passed!' in txt
        keys=[l.split()[1:] for l in txt.splitlines() if l.startswith('MARK_INPUT ')]
        dispatch=[list(map(int,l.split()[1:])) for l in txt.splitlines() if l.startswith('SCENE_PRESS ')]
        draw=[list(map(int,l.split()[1:])) for l in txt.splitlines() if l.startswith('SCENE_DRAW ')]
        states=[l for l in txt.splitlines() if l.startswith('SCENE_STATE ')]
        assert len(dispatch)==len(draw)==len(states)==63 and len(keys)==12
        sig=(keys,states,[v[0] for v in draw])
        if ref is None:ref=sig
        assert ref==sig and [v[0] for v in draw]==[v[0] for v in dispatch]
        readings={}
        for n,(action,index) in enumerate(keys,1):
            assert int(index)==draw[n][0] and action==('flag' if n%2 else 'unflag')
            w.writerow([trial,action,index,dispatch[n][1]/1000,draw[n][1]/1000])
            for endpoint,records in [('dispatch',dispatch),('draw',draw)]:readings.setdefault((action,endpoint),[]).append(records[n][1]/1000)
        for key,vals in readings.items():by.setdefault((trial.split('-')[1],*key),[]).append(statistics.median(vals))
with (r/'mark-results.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['action','endpoint','original_ms','parent_ms','draft_ms'])
    for action in ['flag','unflag']:
        for endpoint in ['dispatch','draw']:w.writerow([action,endpoint,*[round(statistics.median(by[rev,action,endpoint]),3) for rev in ['base','parent','draft']]])
