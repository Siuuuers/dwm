import csv,json,re
from pathlib import Path
root=Path(__file__).resolve().parent
def rows(name):
    with (root/name).open() as f:return list(csv.DictReader(f))
result=rows('timings.csv');component=rows('component.csv');phase=rows('phases.csv')
lines=['# Reopening the Computer in two story states','','The same Computer caret opens the app launcher at the first caption after New Acc on Day 1 and a canonical solo Challenge at line.Day7.untouched.impulse.004 in the loaded Day 7 manual slot. On Day 7 the Computer visit preceding Settings in earlier benchmarks opens the Challenge. It does not construct the desktop launcher on that visit. The caption Settings shortcut separately requests the app desktop.','',
'Each process opened and closed the Computer three times using the visible caret. The reported first-frame interval starts immediately before the synthetic viewport click and ends at the first post-draw callback with the expected surface. Synchronous dispatch ends when the click handler returns. After each close the original caption was active and the scene was unpaused. Returning to the launcher placed focus on Minesweeper; on the open Challenge the Computer caret had focus.','',
'Baseline 86604a57 and candidate '+(root/'candidate.sha').read_text().strip()+' used Godot 4.6.3 standard and the compatibility renderer. Linux used an imported checkout with Xvfb, llvmpipe and Dummy audio. Windows used two verified release packs and one engine executable on one runner. Revision order alternated across fresh process pairs. First and repeat columns in the CSV use the median across processes. Each repeat observation is the median of clicks two and three within a process. Day 1 exercises a separate launcher path as a control. The code change applies to the Challenge.','',
'| Platform | Day and surface | Opening | Baseline (ms) | Candidate (ms) | Faster pairs |','|---|---|---|---:|---:|---:|']
for r in result:
    if r['metric']=='draw':lines.append('| {} | {} | {} | {:.2f} | {:.2f} | {}/{} |'.format(r['platform'],'1, launcher' if r['day']=='1' else '7, Challenge',r['opening'],float(r['baseline_ms']),float(r['candidate_ms']),r['faster_pairs'],r['pairs']))
lines+=['','## Where the opening time goes','',
'Instrumented Linux runs used the baseline with timing markers. Each day and opening has three fresh processes. Nested measurements include their child phases. A repeated marker within one click is summed before taking medians. Baseline player trials were taken separately.','',
'| Day | Phase | First (ms) | Reopen (ms) |','|---|---|---:|---:|']
for day,labels in [('1',['Configure ports','Load and instantiate Computer scene','Mount desktop','Ensure desktop (inclusive)','Hold captions for launcher']),('7',['Begin challenge presentation','Build and bind challenge panel','Configure challenge controls','Read challenge owner','Present worksheet','Hold captions for challenge'])]:
    for label in labels:
        values=[next((f"{float(r['median_ms']):.2f}" for r in phase if r['phase']==label and r['day']==day and r['opening']==stage),'—') for stage in ['first','repeat']]
        lines.append(f'| {day} | {label} | {values[0]} | {values[1]} |')
lines+=['','## Rebuilding the Challenge controls','','The original configure_scene resets the remembered host on every call. A reopen reconstructs the dock buttons, toolbar layout and worksheet presentation, then refreshes the live board. The candidate invalidates the remembered host when the presentation settings change or the previous refresh failed. A changed board host still rebuilds its presentation. Live owner pulls, board validation, worksheet presentation and input availability remain in the refresh path.','',
'The following Linux headless component measurements use the real Challenge panel and a fixture owner with a 324-cell board. The production Day 7 fixture has 64 cells. Each process makes 12 configure_scene calls per case, checking the owner pull, board, accessible Home label and absence of gameplay commands after every call. Four fresh process pairs were interleaved.','',
'| Presentation settings | Baseline (ms) | Candidate (ms) | Faster pairs |','|---|---:|---:|---:|']
for r in component:lines.append('| {} | {:.2f} | {:.2f} | {}/4 |'.format('Alternating palette' if r['alternating_palette']=='True' else 'Unchanged',float(r['baseline_ms']),float(r['candidate_ms']),r['faster_pairs']))
lines+=['','## Regression coverage','',
'The visible Day 1 launcher had the same six accessible app names. On Day 7 each build displayed a never-started solo Challenge with 64 cells, revision zero, Reveal admitted, the same board SHA-256, grid focus index and Home, Flag and Rules labels. Every close returned to the exact caption, and the original manual slot remained byte-identical. parity.csv records the first-frame cropped board image and the board digest by process.']
for host in ('Linux','Windows'):
    sets=[{r['screen'] for r in rows('parity.csv') if r['platform']==host and r['build']==v} for v in ('base','candidate')]
    lines+=['',f'{host} had {len(sets[0])} baseline image hashes and {len(sets[1])} candidate image hashes, with {len(sets[0]&sets[1])} shared.']
for v in ['base','candidate']:
    lines+=['',v.capitalize()+' GUT results follow.']
    for f in [root/'checks'/f'{v}-1.log',*[root/'connected'/f'{v}-{p}.log' for p in ('create','load')]]:
        t=f.read_text();assert 'All tests passed!' in t
        tests=int(re.search(r'^Passing Tests\s+(\d+)',t,re.M)[1]);n=int(re.search(r'^Asserts\s+(\d+)',t,re.M)[1])
        lines+=[f'- {f.parent.name}/{f.name} passed {tests} tests and {n} assertions.']
lines+=['','The connected creator and loader used the real mounted Computer, distinct processes, a shared save directory and test content registration. They exercise first reveal, saving a started board, loading and continuing. Timed player trials measure the unstarted board with default English preferences. Native screen-reader speech, physical input/display latency, other story saves and other hardware were outside these measurements.','',
'Run `python report.py` followed by `python document.py` to validate saved observations and regenerate the report. Live Linux scripts expect HISTORY_GAME to be a disposable imported checkout, HISTORY_FIXTURE to point at the Day 7 player profile, and GODOT_BIN and XVFB_BIN to point at the engine and X server. The Windows workflow commits include the fixture and harness.','',
f'[Draft PR]({(root/"pr.url").read_text().strip()}) · [Release smoke](https://github.com/Siuuuers/dwm/actions/runs/{(root/"export.id").read_text().strip()}) · [Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/{(root/"win.id").read_text().strip()})']
(root/'README.md').write_text('\n'.join(lines)+'\n')
digests=json.loads((root/'cross/digests.json').read_text())
for v in ('seed','base','candidate'):
    assert 'All tests passed!' in (root/'cross'/f'{v}.log').read_text()
ph=rows('attribution.csv')
with (root/'README.md').open('a') as f:
    f.write('\n## Continuing the same saved board\n\nA fresh baseline process created one started board and saved it. Baseline and candidate then loaded separate copies of the same profile and slot in fresh rendered processes. Both closed and reopened the Challenge twice, checked the saved board and owner state after each reopen, and flagged the same hidden cell. The projected board, challenge record, caption, saved checkpoint, profile, branch identity and subsequent board matched between builds. The manual slot checksum was preserved. The board advanced from revision '+str(digests['loaded_revision'])+' to '+str(digests['continued_revision'])+'.\n')
    f.write('\nA separate Linux trace measured the following median cumulative times per Day 7 reopen, in three fresh processes per build. The two owner refreshes are included in each click.\n\n| Phase | Baseline (ms) | Candidate (ms) |\n|---|---:|---:|\n')
    for phase in ['Configure challenge controls','Read challenge owner','Present worksheet']:
        vals=[next(r['median_ms'] for r in ph if r['build']==v and r['phase']==phase and r['opening']=='repeat') for v in ('base','candidate')]
        f.write(f'| {phase} | {vals[0]} | {vals[1]} |\n')
week=(root/'week.log').read_text()
assert 'All tests passed!' in week and week.count('PLAYER_LATENCY {')==868 and int(re.search(r'^Asserts\s+(\d+)',week,re.M)[1])==3456
with (root/'README.md').open('a') as f:
    f.write('\nThe candidate also completed the seven-day headless journey, covering 868 recorded player actions and 3,456 assertions.\n')
p=root/'README.md';s=p.read_text()
s=s.replace('## Where the opening time goes','The Day 7 Challenge reopened faster in all four Linux pairs and all six Windows pairs. Median first openings were slower on both platforms, with two of four Linux and three of six Windows first-opening pairs faster. Each first opening must still build the controls. The Windows Day 1 launcher reopen was effectively unchanged.\n\n## Where the opening time goes')
s=s.replace('Returning to the launcher placed focus on Minesweeper','Opening the Day 1 launcher placed focus on Minesweeper')
p.write_text(s)
