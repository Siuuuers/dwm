from pathlib import Path
from statistics import median
import json,csv
r=Path(__file__).resolve().parent
expected=json.loads((r/'expected.json').read_text())
rows=list(csv.DictReader((r/'timings.csv').open())); phases=list(csv.DictReader((r/'phases.csv').open()))
by_length=sorted(expected,key=lambda k:len(expected[k]))
doc=["# Caption length and drawn dialogue latency","","Each process started an English Day 1 game on the production route, then advanced 12 consecutive authored lines with Enter. Each press waited until the game accepted input. No reveal speed, authored delays, skip settings or input gates were changed. The baseline was `86604a57` and the draft was `"+(r/'candidate.sha').read_text().strip()+"`. Each comparison alternated build order on one machine with Godot 4.6.3, four pairs on Linux and six on Windows.","","The first draw is the first post-draw callback with the correct line ID, the exact authored text installed in a visible caption, and at least one character revealed. Full reveal and next-input eligibility are measured from the same key press. Every line retained caption focus and the seven expected reading-control labels, enabled states and keyboard focus modes.","","| Platform | Characters | Line | First draw, baseline → draft | Full reveal, baseline → draft |","| --- | ---: | --- | ---: | ---: |"]
def get(host,line,metric):
    row,=[x for x in rows if x['host']==host and x['line']==line and x['metric']==metric];return row
def fmt(row):return f"{float(row['baseline']):.1f} → {float(row['draft']):.1f} ms"
for host in ['Linux','Windows']:
    for k in by_length:
        doc.append(f"| {host} | {len(expected[k])} | {k} | {fmt(get(host,k,'draw'))} | {fmt(get(host,k,'complete'))} |")
doc+=["","## CPU time during presentation","","Three additional Linux processes timed sections of the original caption layer’s per-frame callback. Counters start before the key press and stop when the game is ready for the following press. Each entry below is the median of the per-line median costs per callback. Engine rendering, shaping work outside the callback, signal-triggered work outside the callback and the native reveal loop are outside these phase measurements. Timing probes were absent from both builds used for the player latency figures.","","| Callback section | Median µs per callback |","| --- | ---: |"]
summ=sorted(((median(float(x['median_us_per_call']) for x in phases if x['phase']==phase),phase) for phase in {x['phase'] for x in phases}),reverse=True)
for us,phase in summ:doc.append(f"| {phase} | {us:.2f} |")
doc+=["","The phases CSV also retains cumulative CPU time by line. The timings CSV reports first input dispatch, first draw, full reveal, next input eligibility, the largest observed gap between reveal frames, and the number of reveal frames. Durations are milliseconds. Per-line results are medians over fresh processes. Natural text lengths covary with their positions and content; this sample does not isolate text length as a causal factor.","","Linux used Mesa llvmpipe and Xvfb. Windows used the verified release PCKs in the same checksum-pinned standard Godot runtime. Both used dummy audio. Physical monitor scan-out and native speech latency remain unmeasured. Run `python3 report.py` alongside the records to verify digests, focus, receipt SHAs and recompute the three CSVs.","","[Windows comparison]("+json.loads((r/'windows/job.json').read_text())['url']+") · [Draft PR #731](https://github.com/Siuuuers/dwm/pull/731)"]
(r/'README.md').write_text('\n'.join(doc)+'\n')
controls=list(csv.DictReader((r/'controls.csv').open()))
ranking=sorted(((median(float(v['median_us_per_rail_update']) for v in controls if v['check']==check),check) for check in {v['check'] for v in controls}),reverse=True)
doc+=['','## Reading-control checks','','A separate three-process baseline trace timed each eligibility check within caption-control updates. The table shows the median across lines of the mean microseconds charged per update, including updates in which a check was skipped. These costs nest inside the control projection. The CSV also gives cost per actual invocation.','','| Check | µs per rail update |','| --- | ---: |']
for us,k in ranking:doc.append(f'| {k} | {us:.2f} |')
(r/'README.md').write_text('\n'.join(doc)+'\n')
