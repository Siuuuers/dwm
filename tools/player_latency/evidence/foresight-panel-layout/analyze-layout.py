import csv,json,statistics
from pathlib import Path
r=Path(__file__).resolve().parent
with (r/'panel-stages.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['trial','presentations','valid_ms','measure_and_configure_ms','register_ms','worksheet_ms','availability_ms','cell_validations','inclusive_cell_validation_ms'])
    reference=None
    for trial in ['1-parent','2-draft']:
        data=[line.split(' ',2) for line in (r/'trace'/f'{trial}.log').read_text().splitlines() if line.startswith('PANEL_COST ')]
        revisions=[v[1] for v in data]
        if reference is None:reference=revisions
        assert revisions==reference and len(data)>120
        values=[json.loads(row[2]) for row in data]
        w.writerow([trial,len(data),*[round(statistics.median(column)/(1 if i==5 else 1000),3) for i,column in enumerate(zip(*values))]])
sequence=(r/'replay/sequence.txt').read_text().splitlines()
with (r/'layout-replay.csv').open('w',newline='') as f,(r/'layout-calls.csv').open('w',newline='') as calls:
    w=csv.writer(f);w.writerow(['trial','revision','calls','median_us','total_ms','max_ms'])
    cw=csv.writer(calls);cw.writerow(['trial','call','input_change','us']); reference_kinds=None; bykind={}
    byrev={v:[] for v in ['base','parent','draft']}
    for path in sorted((r/'replay').glob('replay-*.log')):
        trial=path.stem.removeprefix('replay-')
        revision=trial.split('-')[1]
        lines=[l for l in path.read_text().splitlines() if l.startswith('LAYOUT_TIMES ')]
        assert len(lines)==1
        times=json.loads(lines[0].split(' ',1)[1]);assert len(times)==len(sequence)
        kind_lines=[l for l in path.read_text().splitlines() if l.startswith('LAYOUT_KINDS ')]
        assert len(kind_lines)==1
        kinds=json.loads(kind_lines[0].split(' ',1)[1])
        if reference_kinds is None: reference_kinds=kinds
        assert kinds==reference_kinds and len(kinds)==len(times)
        for i,(k,t) in enumerate(zip(kinds,times)): cw.writerow([trial,i,k,t])
        for k in sorted(set(kinds)):
            block=[t for c,t in zip(kinds,times) if c==k]
            bykind.setdefault((revision,k),[]).append(statistics.median(block))
        summary=[statistics.median(times),sum(times)/1000,max(times)/1000];w.writerow([trial,revision,len(times),*summary]);byrev[revision].append(summary)
with (r/'layout-medians.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['revision','processes','calls_per_process','median_call_us','total_sequence_ms','max_call_ms'])
    for rev,values in byrev.items():
        assert len(values)==4
        w.writerow([rev,len(values),len(sequence),*[round(statistics.median(c),3) for c in zip(*values)]])

with (r/'layout-by-input.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['revision','input_change','calls_per_process','median_us'])
    for (revision,k),m in sorted(bykind.items()):
        assert len(m)==4
        w.writerow([revision,k,reference_kinds.count(k),statistics.median(m)])
