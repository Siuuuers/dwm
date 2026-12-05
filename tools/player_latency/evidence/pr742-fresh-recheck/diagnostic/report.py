import csv
import json
from pathlib import Path
root=Path(__file__).resolve().parent
rows=[]
for route in ['fresh','restored']:
    for trial in range(1,4):
        lines=(root/route/f'{trial}.log').read_text().splitlines()
        assert not any(x.startswith(('ERROR:','SCRIPT ERROR:')) for x in lines)
        states=[json.loads(x[15:]) for x in lines if x.startswith('CHALLENGE_HINT ')]
        assert len(states)==1, (route,trial,states)
        active,elapsed=states[0]
        assert active == (route=='restored') and elapsed >= 0
        (outcome,)=[json.loads(x[8:]) for x in lines if x.startswith('OUTCOME ')]
        if route=='restored':
            assert 'Verified original manual slot bytes' in lines and outcome == ['line.Day7.untouched.impulse.004','662389c739d6f6af2349dcf9f39bf1119279b9f6b66f5d49bc328f8302003947',True]
        else:
            assert outcome == ['line.Day1.one','line.Day1.one','a36a4358c44971b184ea5670c4470890a5bd45d228c1232287219aa1d9a8086e',True,'CheckComputer']
        rows.append([route,trial,active,elapsed])
with (root/'queries.csv').open('w',newline='') as f:
    writer=csv.writer(f);writer.writerow(['route','trial','priority_requested','query_microseconds']);writer.writerows(rows)
print(rows)
