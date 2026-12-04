from pathlib import Path
import csv,json,statistics
r=Path(__file__).resolve().parents[1]
with (r/'owner.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['revision','function','median_calls_per_press','inclusive_median_ms_per_press'])
    for revision in ('parent','draft'):
        data=(r/('owner-'+revision+'.log')).read_text()
        assert 'All tests passed!' in data
        def states(s):return [l for l in s.splitlines() if l.startswith('SCENE_STATE ')]
        assert len(states(data))==51 and states(data)==states((r/'1-base.log').read_text())
        records=[json.loads(l.split(' ',2)[2]) for l in data.splitlines() if l.startswith('OWNER_COST ')]
        checks=[list(map(int,l.split()[2:])) for l in data.splitlines() if l.startswith('BOARD_CHECK ')]
        assert len(records)==len(checks)==51
        for i,name in enumerate(['_pull_scene','public board projection','_valid_record','_scene_checkpoint','_store_scene_record','_board_action']):
            w.writerow([revision,name,statistics.median(x[0][i] for x in records),statistics.median(x[1][i] for x in records)/1000])
        w.writerow([revision,'check_board',statistics.median(v[0] for v in checks),statistics.median(v[1] for v in checks)/1000])
        built=[int(l.split()[-1]) for l in data.splitlines() if l.startswith('CELLS_BUILT ')]
        assert len(built)==51
        with (r/('cells-'+revision+'.csv')).open('w',newline='') as events:
            out=csv.writer(events);out.writerow(['press','cells_built']);out.writerows(enumerate(built))
