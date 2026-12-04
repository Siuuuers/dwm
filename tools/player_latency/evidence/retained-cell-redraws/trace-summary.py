import csv,statistics,sys
from pathlib import Path
from report import rows
r=Path(__file__).resolve().parent
ref=None
with (r/'redraws.csv').open('w',newline='') as f:
    out=csv.writer(f);out.writerow(['rev','edge','clicks','cell_draws_total','cell_draws_median','cell_presents_total','cell_presents_median','frame_time_median_ms'])
    for trial in ['1-base','2-parent','3-draft']:
        layout,_,_,events=rows(r/'trace'/(trial+'.log'))
        if ref is None:ref=(layout,list(events))
        assert ref==(layout,list(events))
        for pressed in [1,0]:
            frames=[v['ROUND_DRAW'] for k,v in events.items() if k[-1]==pressed]
            times,draws,presents=zip(*frames)
            out.writerow([trial.split('-')[1],'press' if pressed else 'release',len(draws),sum(draws),statistics.median(draws),sum(presents),statistics.median(presents),round(statistics.median(times)/1000,3)])
