from pathlib import Path
import csv,re
root=Path(__file__).resolve().parent
def read(name):
    with (root/name).open() as f:return list(csv.DictReader(f))
t=read('timings.csv'); rows=['# The first Challenge and Rules clicks','',
'At the saved Day 7 caption, the Computer caret opens a 64-cell unstarted Challenge. We compared the original game at 86604a57 with a one-file experiment that loads MinesweeperInformationSheet.gd on the first Rules or Assignments request and retains the script for that worksheet. The original worksheet preloads the script. In both builds, the information sheet itself is constructed on request. The experiment is on a measurement branch.','',
'Each fresh process restores the same Day 7 manual slot through the normal title and Backup controls, waits for the caption, and repeats the following sequence three times. It opens the Computer, clicks Rules, returns to the toolbar, then closes the Computer. The first-frame timers end at Godot’s next post-draw callback with the expected surface visible. The Rules click follows three process frames and a post-draw callback after the first image check. The two-click total is computed within each trial, excluding the harness, checks and intervening frames. Repeats use the within-process median of the second and third sequences. All main comparisons use eight pairs in alternating revision order per host, Godot 4.6.3 standard, the compatibility renderer and Dummy audio. Windows uses validated release packs on the same runner. Linux uses an imported checkout and Xvfb with software OpenGL.','',
'| Host | Visit | Action | Baseline (ms) | Experiment (ms) | Faster pairs |','|---|---|---|---:|---:|---:|']
for r in t:
    if r['metric']=='draw':
        label={'COMPUTER':'Open Challenge','RULES':'Open Rules','sum':'Two clicks combined'}[r['action']]
        rows.append(f"| {r['platform']} | {r['stage']} | {label} | {float(r['baseline_ms']):.2f} | {float(r['candidate_ms']):.2f} | {r['faster_pairs']}/8 |")
rows+=['','## First-opening attribution','',
'Three instrumented baseline processes and three on draft #730 at 6cdf9323 timed the direct load call, constructing the panel, mounting it and binding its owners. These are observations from separate fresh processes. The load duration includes any time waiting for the engine’s existing resource requests. It is not a pure script parsing or disk read measurement.','',
'| First-opening phase | Baseline (ms) | #730 (ms) |','|---|---:|---:|']
p=read('first-phases.csv')
for phase in [r['phase'] for r in p if r['build']=='base']:
    a,b=[next(r['median_ms'] for r in p if r['phase']==phase and r['build']==v) for v in ('base','prior')]
    rows.append(f'| {phase} | {a} | {b} |')
rows+=['','An additional Linux probe recorded the script cache before opening the Challenge, after opening it, and after opening Rules. The baseline had the information-sheet script cached by the time the board appeared. The experiment first cached it when Rules appeared. Repeated Rules visits reused it. A separate split probe requests the individual dependencies in sequence and holds references until the panel is constructed. Some initially uncached requests coincide with ongoing background loading and make later dependencies appear cached. load-breakdown.csv gives the observed call times and cache counts. They cannot be used to assign all the wait to a particular source file.','',
'## Timing relative to the background loader','',
'StartupLoader already queues the Challenge script after startup. Four paired Linux processes per build and condition clicked either as soon as the harness admitted the action or after the loader recorded the script as ready. Waiting is included in the caption-to-board column. This experiment changes player timing only for measurement.','',
'| Build | Condition | Ready before click | Caption to click (ms) | Click to board (ms) | Caption to board (ms) | Rules (ms) |','|---|---|---:|---:|---:|---:|---:|']
for r in read('pacing.csv'):
    rows.append('| {} | {} | {}/4 | {:.1f} | {:.1f} | {:.1f} | {:.1f} |'.format(r['build'],r['condition'],r['panel_ready'],*[float(r[k]) for k in ('caption_to_click_ms','click_to_board_ms','caption_to_board_ms','rules_ms')]))
rows+=['','## Behavior checks','',
'The probe checks the Day 7 caption and board identity, revision, actions, accessible names, focus, Rules text and Return control. On Return, focus is restored to the Rules button and the board digest matches. Closing the Computer returns to the same caption with the scene unpaused. Every process checks the original manual slot bytes. Board and Rules images are sampled in a 640 × 350 region. parity.csv records their digests.','']
for host in ('Windows','Linux'):
    pr=[r for r in read('parity.csv') if r['platform']==host]
    for k in ('board_image','rules_image'):
        a,b=[{r[k] for r in pr if r['revision']==v} for v in ('base','candidate')]
        rows.append(f'{host} {k.replace("_"," ")} had {len(a)} baseline and {len(b)} candidate image hashes, with {len(a&b)} shared.\n')
for v in ('base','candidate'):
    files=sorted((root/'checks').glob(v+'-test*.log'));assert len(files)==6
    tests=asserts=0
    for f in files:
        log=f.read_text();assert 'All tests passed!' in log,f
        tests+=int(re.search(r'^Passing Tests\s+(\d+)',log,re.M)[1]);asserts+=int(re.search(r'^Asserts\s+(\d+)',log,re.M)[1])
    rows.append(f'{v.capitalize()} passed {tests} focused tests and {asserts:,} assertions covering the information sheet, worksheet, palette components, Challenge panel, toggle bindings and new-board bindings.\n')
rows+=['Physical input and display latency, native screen-reader speech, other GPUs and other saves were outside the timed workload. The operating-system page cache was allowed to warm. The Linux logs occasionally report an ObjectDB exit warning on both code paths across the measurement and trace runs.','',
'Run `python report.py` then `python document.py` to validate the saved data and regenerate the CSVs and report. The Linux scripts expect HISTORY_GAME to be a disposable imported checkout, HISTORY_FIXTURE the Day 7 manual profile, and GODOT_BIN and XVFB_BIN the Godot executable and Xvfb. The Windows workflow validates the release packs against their receipts.','',
f'[Experiment commit](https://github.com/Siuuuers/dwm/commit/{(root/"candidate.sha").read_text().strip()}) · [Windows build and save smoke](https://github.com/Siuuuers/dwm/actions/runs/{(root/"export.id").read_text().strip()}) · [Windows workload](https://github.com/Siuuuers/dwm/actions/runs/{(root/"win.id").read_text().strip()})']
(root/'README.md').write_text('\n'.join(rows)+'\n')
p=root/'README.md';s=p.read_text()
s=s.replace('## First-opening attribution','The experiment lowered the first Windows Challenge median by 6.37 ms and the Linux median by 0.12 ms. The first Rules click was slower in all 16 pairs across both hosts. The median of the two clicks combined rose on both platforms. This change stayed on the benchmark branch.\n\n## First-opening attribution')
p.write_text(s)
with (root/'README.md').open('a') as f:
    f.write('\n## Linux exit warning follow-up\n\nGodot occasionally reported ObjectDB instances remaining at shutdown in the ordinary and instrumented tests. exit-warnings.csv records the exit status for fresh verbose runs. Four additional processes opened and returned from Rules 32 times and recorded the engine’s object counts four frames after closing the Computer. The columns show the observed ranges after cycles 5 through 32. These counters cover the active process and do not identify an object remaining during shutdown.\n\n| Build | Process | Nodes | Orphan nodes | Resources | Objects |\n|---|---:|---:|---:|---:|---:|\n')
    for v in ('base','candidate'):
        for i in (1,2):
            subset=[r for r in read('lifetime.csv') if r['revision']==v and int(r['process'])==i and int(r['trial'])>=4]
            ranges=[]
            for k in ('nodes','orphan_nodes','resources','objects'):
                nums=[int(float(r[k])) for r in subset];ranges.append(f'{min(nums)}–{max(nums)}')
            f.write(f'| {v} | {i} | '+' | '.join(ranges)+' |\n')
