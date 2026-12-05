from pathlib import Path
import csv,json,re
p=Path(__file__).resolve().parent
def read(f):return list(csv.DictReader((p/f).open()))
s=read('summary.csv');rs=read('restore-summary.csv')
print('''# Preloading the optional Minesweeper app

The [previous first-launch trace](https://github.com/Siuuuers/dwm/tree/1c2387afdad7d4390889b96c5654b73af10800a7/tools/player_latency/evidence/desktop-mines-footer) identified synchronous scene loading as the largest measured step. The control in this study combines #685, #686, #691 and #741. The candidate adds the existing MinesweeperApp.tscn to the end of ApplicationBootstrap.BACKGROUND_RESOURCES. StartupLoader runs these optional requests one at a time after runtime setup and retains completed resources. The app's usual load and admission code still runs on click. In the filenames and CSVs 'base' is the four-draft control and 'three' is the preloading candidate. Both descend from the campaign baseline 86604a57.

## Fresh Day 1 account

Godot 4.6.3 with compatibility rendering and dummy audio. Each fresh profile reached the first caption, opened Computer, visited Contacts, Shop and Minesweeper for the first time in one of all six orders, returned Home between visits, closed, reopened and closed Computer. Each order had two matched process pairs with reversed build order. Each host ran 24 processes. Windows used release PCKs on a single windows-2022 runner; Linux used an imported project, Xvfb and llvmpipe. The comparable metric is input to first completed draw on the same host. Per-process sums exclude gaps between actions.\n''')
def table(metrics,restore=False):
 print('| Measure | Linux control → preload | Faster/lower pairs | Windows control → preload | Faster/lower pairs |\n|---|---:|---:|---:|---:|')
 for scope,key,label in metrics:
  cols=[label]
  for h in ['linux','windows']:
   if restore:
    r,=[r for r in rs if r['host']==h and r['metric']==key];a,b,n,t=r['control'],r['candidate'],r['candidate_lower_pairs'],'6'
   else:
    r,=[r for r in s if r['host']==h and r['scope']==scope and r['metric']==key];a,b,n,t=r['baseline_ms'],r['candidate_ms'],r['faster_pairs'],r['pairs']
   cols.extend([f'{float(a):.2f} → {float(b):.2f}',n+'/'+t])
  print('| '+' | '.join(cols)+' |')
table([('all','new_account','New Account to caption, ms'),('all','desktop','Open desktop, ms'),('all','contacts','First Contacts, ms'),('all','shop','First Shop, ms'),('all','minesweeper','First Minesweeper, ms'),('minesweeper','first','Minesweeper as first app, ms'),('minesweeper','later','Minesweeper as second/third app, ms'),('all','app_draw_sum','Three app openings, summed ms'),('all','account_through_close_sum','All measured intervals through first close, summed ms')])
print('\n### Resource state immediately before clicking Minesweeper\n')
for h in ['linux','windows']:
 for v in ['base','three']:
  rows=[r for r in read('mine-ready.csv') if r['host']==h and r['variant']==v]
  print('- '+h+' '+v+': '+str(sum(r['loader_ready']=='True' for r in rows))+'/12 completed by StartupLoader, '+str(sum(r['active_path']=='res://scenes/apps/MinesweeperApp.tscn' for r in rows))+'/12 active Minesweeper requests, '+str(sum(r['engine_cached']=='True' for r in rows))+'/12 present in the engine cache.')
print('''\n## Existing Day 7 manual save\n
A separate six-pair comparison per host opened a restored challenge three times. The two builds used the same profile, saved line and original manual-slot bytes. This route does not use the desktop Minesweeper app. Memory is Godot's reported static allocation in MiB, not process RSS or video memory. Resource counts are the engine's live resource count when sampled. The runner timings and counters include all normal engine activity.\n''')
table([('',key,label) for key,label in [('LOAD_US','Load through fully revealed caption, ms'),('first_challenge_ms','First challenge click to draw, ms'),('LOAD_AND_PANEL_US','Load through first challenge draw, ms'),('challenge_static_MiB','Static memory at first challenge, MiB'),('challenge_resource_count','Resource count at first challenge')]],True)
print('''\n## Equivalence checks\n
The fresh runs compared visible controls, accessibility names, enabled and focus states, focused control identity, Home navigation and final caption. Two separately rendered Linux visit orders compared Minesweeper public board state, footer controls and exact app/footer pixels. The Day 7 runs checked all three challenge captures, focus, caption and original slot bytes. Native speech and physical scan-out were outside these measurements.\n''')
for v in ['base','three']:
 t=(p/'checks'/f'{v}.log').read_text();print('- '+v+' passed '+re.search(r'Passing Tests\s+(\d+)',t)[1]+' bootstrap and Minesweeper app/panel/grid tests ('+re.search(r'Asserts\s+(\d+)',t)[1]+' assertions).')
for name,root in [('Day 1 Windows job',p),('Day 7 Windows job',p/'restored')]:print('\n['+name+']('+json.loads((root/'windows/run.json').read_text())['url']+')')
print('\nSet HISTORY_GAME to a disposable imported original checkout, GODOT_BIN and XVFB_BIN to the matching executables, and HISTORY_FIXTURE to the Day 7 issuer-title-profile at 95bb4f87. Run measure.sh then followup.sh. analyze.py, verify.py and check-pixels.py check the captured results. The two windows directories include the packaged release workflows and drivers.')
