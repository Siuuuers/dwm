import csv
import json
from collections import defaultdict
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
samples = []
warm = []
summary = []
paired = []
states = {}
values = defaultdict(dict)
order = (root/'order.txt').read_text().splitlines()
assert len(order) == len(set(order)) == 18
for route in ('fresh', 'restored'):
    for host in ('linux', 'windows'):
        for trial in order:
            variant, block = trial.split('-')
            path = root/route/host/(trial+'.log')
            lines = path.read_text().splitlines()
            assert not any(l.startswith(('ERROR:', 'SCRIPT ERROR:')) for l in lines), path
            def records(key):
                return [json.loads(l[len(key)+1:]) for l in lines if l.startswith(key+' ')]
            def only(key):
                val, = records(key)
                return val
            def sample(metric, microseconds):
                assert microseconds >= 0
                ms = microseconds/1000
                samples.append([route,host,variant,block,metric,ms])
                values[route,host,metric][variant,int(block)] = ms
            for name, ready in only('WARM').items():
                warm.append([route,host,variant,block,name,ready])
            outcome = only('OUTCOME')
            if route == 'fresh':
                assert 'RUNTIME_AT_CLICK false' in lines
                assert outcome == ['line.Day1.one','line.Day1.one','a36a4358c44971b184ea5670c4470890a5bd45d228c1232287219aa1d9a8086e',True,'CheckComputer']
                launcher = only('LAUNCHER')
                apps = records('APP')
                assert len(launcher[0]) == 6 and len(apps) == 3
                state = [launcher,apps,outcome]
                sample('new_account_to_caption',only('OPEN_US'))
                times = records('TIMING')
                assert len(times) == 10
                for name,dispatch,draw in times:
                    assert dispatch <= draw
                    sample(name+'_dispatch',dispatch)
                    sample(name+'_draw',draw)
                sample('sum_first_app_draws',sum(t[2] for t in times if t[0] in ('contacts','shop','minesweeper')))
            else:
                assert 'Verified original manual slot bytes' in lines
                assert outcome == ['line.Day7.untouched.impulse.004','662389c739d6f6af2349dcf9f39bf1119279b9f6b66f5d49bc328f8302003947',True]
                sample('load_to_caption',only('LOAD_US'))
                sample('load_through_first_panel',only('LOAD_AND_PANEL_US'))
                state = [outcome]
                clicks = records('COMPUTER')
                assert len(clicks) == 3
                for i,c in enumerate(clicks):
                    assert c['trial'] == i and c['surface'] == 'challenge' and c['detail']['phase'] == 'never_started' and not c['spans']
                    state.append([c[k] for k in ('line','surface','focus','detail')])
                    sample(f'open_{i+1}_draw',c['draw'])
                    sample(f'open_{i+1}_dispatch',c['dispatch'])
            assert states.setdefault((route, host),state) == state, path

for (route,host,metric),t in sorted(values.items()):
    assert len(t) == 18
    for v in ('base','three','four'):
        m = [t[v,i] for i in range(1,7)]
        summary.append([route,host,metric,v,min(m),median(m),max(m)])
    for a,b in [('base','three'),('three','four'),('base','four')]:
        diffs = [t[b,i]-t[a,i] for i in range(1,7)]
        paired.append([route,host,metric,a,b,median(diffs),sum(d<0 for d in diffs)])
def write(name,fields,rows):
    with (root/name).open('w',newline='') as f:
        writer=csv.writer(f)
        writer.writerow(fields.split())
        for row in rows:
            writer.writerow([round(x,3) if type(x) is float else x for x in row])
write('samples.csv','route host variant block metric ms',samples)
write('summary.csv','route host metric variant min_ms median_ms max_ms',summary)
write('paired.csv','route host metric before after median_paired_difference_ms faster_blocks_of_6',paired)
write('loader-state.csv','route host variant block path resource_ready',warm)
