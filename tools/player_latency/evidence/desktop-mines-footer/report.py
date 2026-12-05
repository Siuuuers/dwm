from pathlib import Path
import csv,json,re
p=Path(__file__).resolve().parent
def read(f):return list(csv.DictReader((p/f).open()))
s=read('summary.csv')
print('''# Minesweeper first launch with an external footer

This comparison measures the additional effect of draft #691 (dec6def1) on top of the three desktop drafts #685, #686 and #741 (3e2b9dae). The [previous all-orders benchmark](https://github.com/Siuuuers/dwm/tree/3012439e8d17d71c038cd0bd8587b5e0db87dcb4/tools/player_latency/evidence/desktop-visit-orders) compared those three drafts with the game baseline 86604a57. This comparison uses the three drafts as its control. In the retained filenames and CSVs, “base” denotes the three drafts and “three” denotes the same runtime plus #691. The changed production files are ComputerDesktop.gd and MinesweeperApp.gd. The candidate prepares the panel for the external footer before its first presentation instead of reconfiguring the entire panel after attaching the footer.

Every fresh English Day 1 process opens New Account and Computer, visits Contacts, Shop and Minesweeper in one of all six visit orders, returns Home after each app, and closes, reopens and closes Computer. Each order has two matched pairs, reversing the order of builds on the second repeat. Each platform has 24 process launches. Windows uses Godot 4.6.3 console with matched release PCKs on one windows-2022 runner. Linux uses the same imported Godot version with Xvfb and llvmpipe; both use the compatibility renderer and dummy audio.

## Player timings

Medians in milliseconds. Faster-pair counts are within the same order and repeat. First app visits sum only the three app click-to-first-draw intervals. The longer route also includes New Account to caption, the first desktop opening, three Home returns, and closing the desktop. Intentional timing is preserved.

| Action | Linux control → candidate (ms) | Faster pairs | Windows control → candidate (ms) | Faster pairs |
|---|---:|---:|---:|---:|''')
for scope,metric,label in [('all','minesweeper','Minesweeper, all visits'),('minesweeper','first','Minesweeper as first app'),('minesweeper','later','Minesweeper after another app'),('all','contacts','Contacts'),('all','shop','Shop'),('all','app_draw_sum','Three first app visits, summed'),('all','account_through_close_sum','New Account through first close, measured intervals summed')]:
 cells=[label]
 for h in ['linux','windows']:
  r,=[r for r in s if (r['host'],r['scope'],r['metric'])==(h,scope,metric)];cells.extend([f"{float(r['baseline_ms']):.2f} → {float(r['candidate_ms']):.2f}",r['faster_pairs']+'/'+r['pairs']])
 print('| '+' | '.join(cells)+' |')
print('''
## Separate traces

On each platform a further 12 processes exercised each build once per visit order. Probes timed individual loader, construction, presentation and layout operations during the Minesweeper click through first draw. Nested timings overlap. These diagnostic builds were excluded from the player timing table. Rows show the median number of calls in one opening and the median of its summed inclusive time.

| Host | Operation | Control calls | Candidate calls | Control (ms) | Candidate (ms) |
|---|---|---:|---:|---:|---:|''')
for r in read('phase-summary.csv'):
 print('| '+' | '.join([r['host'],r['method'],r['base_calls'],r['candidate_calls'],f"{float(r['base_ms']):.3f}",f"{float(r['candidate_ms']):.3f}"])+' |')
print('''
## Regression coverage

All paired player runs checked the active app, visible buttons and accessible labels, focus, Home navigation and final caption identity. Contacts focus nodes carry different Godot-generated names depending on how many controls were constructed earlier. The separate traces checked focused control class, accessibility name, sibling index and position on every app, and compared the complete public Minesweeper panel state, visible footer buttons and per-pixel hashes of the app viewport and external footer at the first drawn frame. This route opens the Day 1 app without playing a board. Native speech, physical input and screen scan-out are outside the measurements.
''')
for v in ['base','three']:
 t=(p/'checks'/f'{v}.log').read_text();print('- '+v+' passed '+re.search(r'Passing Tests\s+(\d+)',t)[1]+' Minesweeper app, panel and grid tests with '+re.search(r'Asserts\s+(\d+)',t)[1]+' assertions.')
print('\n[Windows release run]('+json.loads((p/'windows/run.json').read_text())['url']+')')
print('\nTo reproduce, set HISTORY_GAME to a disposable imported original baseline checkout and set GODOT_BIN and XVFB_BIN. Run measure.sh, phases/prepare.py and followup.sh sequentially. The windows directory contains the release workflow and driver. analyze.py, profile-results.py and verify-windows.py verify the retained logs.')

print("[Windows diagnostic run]("+json.loads((p/"verified-phase/windows/run.json").read_text())["url"]+")")
