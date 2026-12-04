from pathlib import Path
import csv,json,statistics
root=Path(__file__).resolve().parents[1]
data=(root/'owner-profile.log').read_text()
assert 'All tests passed!' in data
reference=(root/'3-draft.log').read_text()
def states(s):return [l for l in s.splitlines() if l.startswith('SCENE_STATE ')]
assert states(data)==states(reference) and len(states(data))==51
records=[json.loads(l.split(' ',2)[2]) for l in data.splitlines() if l.startswith('OWNER_COST ')]
assert len(records)==51
with (root/'owner.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['function','median_calls_per_press','inclusive_median_ms_per_press'])
    for i,name in enumerate(['_pull_scene','_project_board','_valid_record','_scene_checkpoint','_store_scene_record','_board_action']):
        w.writerow([name,statistics.median(rec[0][i] for rec in records),statistics.median(rec[1][i] for rec in records)/1000])
