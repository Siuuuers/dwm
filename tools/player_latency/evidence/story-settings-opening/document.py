from pathlib import Path
import csv,re,json
root=Path(__file__).resolve().parent
def read(name):return list(csv.DictReader((root/name).open()))
baseline=read('timings.csv');mount=read('mount.csv');spans=read('spans.csv')
def table(rows):
    lines=['| Platform | Day | Computer visited before Settings | Opening | Control (ms) | Candidate (ms) | Faster pairs |','|---|---:|---|---|---:|---:|---:|']
    for r in rows:
        if r['metric']!='draw':continue
        lines.append('| {} | {} | {} | {} | {:.2f} | {:.2f} | {}/4 |'.format(r['platform'],r['day'],'Yes' if r['prior_computer_visit']=='1' else 'No',r['opening'],float(r['control_ms']),float(r['candidate_ms']),r['candidate_faster_pairs']))
    return lines
def spans_table():
    lines=['| Day 7 first opening, without a prior Computer visit | Baseline (ms) | #672 (ms) |','|---|---:|---:|']
    for method in ['ApplicationBootstrap.open_scene_settings','ApplicationBootstrap._ensure_scene_desktop','ComputerDesktop.open_app','SettingsContent._ready','SettingsContent._build_content','SettingsControlsSheet._ready','SettingsPanelController.bind','SettingsPanelController.refresh']:
        vals=[next(r['inclusive_ms'] for r in spans if r['method']==method and r['build']==v and r['prior_computer_visit']=='0' and r['stage']=='first') for v in ('base','draft')]
        lines.append(f'| {method} | {float(vals[0]):.2f} | {float(vals[1]):.2f} |')
    return lines
lines=['# Opening Settings from the story caption','',
'The seven-day headless #728 regression logged 868 actions and passed 3,456 assertions. Its longest single measured action was the first Day 1 Settings click at 524.18 ms. The next two Settings clicks took 32.66 and 36.98 ms. This is one run through the regression fixture. Its frame endpoint is a headless process frame. journey.csv summarizes that run. Caption measurements include the harness wait for the line. The engine presentation acknowledgement is reported separately where available.',
'',
'## Production startup and first drawn frame','',
'The caption-rail Settings button opens the story Computer, then its Settings app. On a first visit, the click can pay for both. We compared original 86604a57 and draft #672 at 5575f79 using the normal game startup route. Day 1 uses New Acc. Day 7 restores the same occupied manual slot at the title. Each process waits for the caption to finish revealing. In one scenario the player first opens and closes Computer using its caret. That separate visit is outside the Settings timing. Each process opens and closes Settings three times. Each click ends at the first drawn frame with the Settings window visible and active. The reopen statistic is the median of the second and third clicks within a process. All comparisons use four pairs of fresh processes with alternating revision order on the same host.', '']+table(baseline)+['',
'Both platforms ran Godot 4.6.3 standard under the compatibility renderer with Dummy audio. Windows used the original and draft release packs with the same engine executable. Linux used an imported checkout, Xvfb and software OpenGL. The Linux system speech backend reported an unavailable synthesizer while Settings queried the installed voices. The tests cover the visible Settings controls with this backend. Native speech and physical input or display timing were outside the workload.',
'',
'The test checks the same seven categories, English accessible name of Language, focus on LanguageCategory, a 720 × 420 Settings image region, the exact caption ID after closing, and an unpaused scene. The manual save stayed byte-identical on Day 7. These observations cover the English default settings and do not time navigation through the other categories.', '',
'## First-opening costs on Linux','',
'Three instrumented processes per build and warm-up condition time nested methods on Day 7. Each method duration includes its children. Adding parent and child times would double-count work. The paired click timings above used uninstrumented builds.', '']+spans_table()+['',
'## Experimental category construction','',
'The second Linux comparison uses #672 as its control. The prototype moves one add_child call until after the category controls have been constructed. The same child controls and signals are created. Each process starts without a prior Computer visit.', '']+table(mount)+['',
'This experiment has no game PR. Its comparison is Linux-only. The focused check logs accompany the benchmark.',
'',
'Run `python report.py` and `python document.py` to validate saved observations and regenerate the CSVs and this report. For a fresh run, point HISTORY_GAME at a disposable imported checkout, HISTORY_FIXTURE at tests/manual/issuer-title-profile from the workflow branch, and GODOT_BIN and XVFB_BIN at the Linux engine and X server. The shell drivers use Bash, git, rg and fresh profiles for every process. The Windows PowerShell driver verifies the release receipts before measuring. windows-records.json contains timing records from the successful workflow.',
'',
f'[Draft #672](https://github.com/Siuuuers/dwm/pull/672) · [Windows build smoke](https://github.com/Siuuuers/dwm/actions/runs/{(root/"export.id").read_text().strip()}) · [Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/{(root/"win.id").read_text().strip()})']
(root/'README.md').write_text('\n'.join(lines)+'\n')
text=(root/'README.md').read_text()
phases=sorted((r for r in read('theme.csv') if r['opening']=='first'),key=lambda r:-float(r['median_ms_when_called']))
parts=['A second Linux trace split the first Day 7 text-size update on #672 into phases. Each value is the median accumulated time for the named phase over three fresh processes.','', '| Presentation phase | Median (ms) |','|---|---:|']
parts += [f"| {r['phase']} | {float(r['median_ms_when_called']):.2f} |" for r in phases]
text=text.replace('## Experimental category construction','\n'.join(parts)+'\n\n## Experimental category construction')
text=text.replace('This experiment has no game PR.', 'Attaching each category after construction increased median first-opening time on Day 1 and Day 7. The prototype stayed on an experiment branch.')
for build in ('draft','mount'):
    tests=asserts=0
    logs=list((root/'checks').glob(build+'-*.log'));assert len(logs)==4
    for f in logs:
        t=f.read_text()
        assert 'All tests passed!' in t,f
        tests+=int(re.search(r'^Passing Tests\s+(\d+)',t,re.M)[1])
        asserts+=int(re.search(r'^Asserts\s+(\d+)',t,re.M)[1])
    text+=f'\nThe four focused Settings suites on {build} passed {tests:,} tests and {asserts:,} assertions.\n'
text=text.replace('The manual save stayed byte-identical','On Linux, both baseline and #672 produced two image hashes across fresh Day 1 processes. The two captured crops differ only at x=392, y=346–348 (three pixels in 302,400). Their cause is unresolved. Each process produced the same hash on all three opens. The accompanying CSVs record every image hash by build and platform. The manual save stayed byte-identical')
text=text.replace('and `python document.py`','then `python theme/report.py` and `python document.py`')
(root/'README.md').write_text(text)
text=(root/'README.md').read_text()
text=text.replace('Both platforms ran Godot','With no prior Computer visit, Windows reopens went from 52.99 to 35.53 ms on Day 1 and 51.98 to 34.60 ms on Day 7. First openings on Windows improved on Day 1 and regressed slightly on Day 7. Linux reopens improved on both days while its median first openings rose on both days. The Windows crop had one hash per day across all processes and builds.\n\nBoth platforms ran Godot')
(root/'README.md').write_text(text)
