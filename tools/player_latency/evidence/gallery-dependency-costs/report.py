from pathlib import Path
import csv,json,re
p=Path(__file__).resolve().parent
def read(n):return list(csv.DictReader((p/n).open()))
def cell(x):return f'{float(x):.1f}'
m={(r['host'],r['variant'],r['metric']):r['median_ms'] for r in read('timing-medians.csv')}
cost=read('resource-summary.csv');t=read('threaded-comparison.csv')
print('''# Gallery dependencies and threaded loading

## Workload

The diagnostic uses the [Gallery deferral experiment](https://github.com/Siuuuers/dwm/tree/e82e7f355509769461421acef9d966612d80d8a2/tools/player_latency/evidence/gallery-warmup-return). The player opens New Account as soon as the title is actionable, visits Contacts, Shop and Minesweeper, closes the desktop and opens Pause. This leaves the Gallery scene unloaded and StartupLoader idle. Just before requesting Return to Title, the driver runs one of four probes. Each probe has four fresh processes per host, balanced across ordinal positions.

- Normal performs no extra load.
- Direct synchronously loads the complete Gallery scene.
- Forward individually loads ten preloaded dependencies of GalleryScene.gd and the five other external scene scripts, then loads GalleryScene.gd and the packed scene.
- Reverse flips the order of those fifteen dependencies, then loads the same root script and packed scene.

The probes retain each resource until exit. Times include nested loads and engine work. Measuring an individual script changes the load order, so these rows cannot be summed to explain the engine's normal threaded load. The driver then returns through the production pause controller, clicks Gallery, visits Artwork and Dialogue and returns to Records. Each click is timed through the next completed draw.

The second experiment uses the same player route without profiling. It switches on Godot's optional dependency subthreads only for the Gallery scene request. Each host runs four counterbalanced blocks with four builds. The original schedule runs at 86604a57 with and without subthreads. The deferred schedule runs at defer.sha with and without them. Each individual pair differs only in the flag supplied to ResourceLoader.load_threaded_request. Use the timing of the full return to Gallery to account for time spent before the Gallery click.

Both hosts use Godot 4.6.3, compatibility rendering, dummy audio and a private profile per trial. Linux uses an imported checkout with Xvfb and llvmpipe. Windows uses release PCKs with the matching standard console executable on one windows-2022 runner per cohort.
''')
for h in ['linux','windows']:
 print('## '+h.capitalize()+'\n')
 print('| Diagnostic | Explicit loads (ms) | Return through drawn Gallery (ms) | Sum per trial, median (ms) |\n|---|---:|---:|---:|')
 for v in ['normal','direct','forward','reverse']:
  print('| '+v+' | '+' | '.join(cell(m[h,v,k]) for k in ['probe_load','return_through_gallery','load_plus_return'])+' |')
 print('\n| Resource | Forward (ms) | Reverse (ms) |\n|---|---:|---:|')
 paths={r['path'] for r in cost if r['host']==h and r['mode']=='forward'}
 def time(mode,path):return float(next(r['median_ms'] for r in cost if r['host']==h and r['mode']==mode and r['path']==path))
 for path in sorted(paths,key=lambda k:-time('forward',k))[:7]:
  print(f"| {path.rsplit('/',1)[-1]} | {time('forward',path):.1f} | {time('reverse',path):.1f} |")
 print('\n| Schedule | Measurement | Default (ms) | Subthreads (ms) | Faster blocks |\n|---|---|---:|---:|---:|')
 for schedule in ['base','cold']:
  for k,label in [('new_account_desktop','New Account through desktop'),('shop','First Shop draw'),('return_through_gallery','Return through Gallery'),('gallery_open','Gallery click to draw'),('tab_artwork','Artwork tab'),('tab_dialogue','Dialogue tab'),('tab_records','Records tab')]:
   row,=[r for r in t if r['host']==h and r['schedule']==schedule and r['metric']==k]
   print(f"| {schedule} | {label} | {cell(row['serial_ms'])} | {cell(row['parallel_ms'])} | {row['faster_blocks']}/4 |")
 print()
print('## Verification\n')
for v in ['base','baseparallel','coldparallel']:
 log=(p/f'threaded/checks/{v}.log').read_text()
 assert 'All tests passed' in log
 print('- '+v+' passed '+re.search(r'Passing Tests\s+(\d+)',log)[1]+' tests and '+re.search(r'Asserts\s+(\d+)',log)[1]+' assertions.')
print('\nBefore each suite, six creator-process tests with 70 assertions persisted the Dialogue Library fixture. Its fresh-process restore was then included in the 84-test suite. All timing runs matched the reference launcher and dialogue outcome. The three Gallery tabs matched the recorded selection, accessible label and keyboard focus. Saved Day 7 restored to the same line with byte-identical source slots and matching rendered drawer states in English and Japanese/English. Linux could not enumerate audible system voices in this environment.')
print('\n## Reproduction\n\nUse a disposable imported checkout containing the recorded revisions. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN. Run bash measure.sh, bash threaded/measure.sh and bash threaded/checks.sh, then python3 threaded/restore-check/check.py. The Windows runs use the workflow and pack drivers under each windows/ directory. Regenerate the summary CSVs with python3 analyze.py.')
for prefix,title in [('', 'Windows dependency diagnostics'),('threaded/', 'Windows subthread comparison')]:
 r=json.loads((p/(prefix+'windows/run.json')).read_text());print('\n['+title+']('+r['url']+')')
