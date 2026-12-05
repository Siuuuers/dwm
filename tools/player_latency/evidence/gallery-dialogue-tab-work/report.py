from pathlib import Path
import csv,json
p=Path(__file__).resolve().parent
rows=list(csv.DictReader((p/'summary.csv').open()))
print('''# First and repeat Dialogue Library tab visits

The [Gallery dependency measurements](https://github.com/Siuuuers/dwm/tree/0e547d73d48c865642cd68ca746d33c722c36c8c/tools/player_latency/evidence/gallery-dependency-costs) found that loading DialogueLibrary.gd contributes to opening Gallery. This experiment moves creation of the Dialogue Library controls from Gallery startup to the first Dialogue visit. The experiments retain the tab after its first visit. Artwork stays available with its current row state and texture before a visit, as required by the existing artwork regression tests.

The first cohort compares the baseline and on-demand script and controls on two schedules. The baseline schedule is commit 86604a57. The cold schedule uses the earlier experimental Gallery-preload deferral. A single GalleryScene.gd change is applied independently to each. The four builds rotate through four matched blocks. The second cohort uses the baseline schedule and compares three builds in all six orders. The third build retains the original script preload and delays only creating and configuring the controls.

Each process uses a fresh profile, opens New Account as soon as title is actionable, opens the desktop, visits Contacts, Shop and Minesweeper, returns through Pause to title, and clicks Gallery. After the first Gallery draw the driver clicks Artwork, Dialogue, Records, Dialogue, Artwork, Records. The first Dialogue visit shows the empty Library. A separate rendered test covers reached passages. Every visit checks the active tab, accessible name and focus. Times extend through a completed draw. Intervals from Return through six tab visits use a single elapsed clock, including transition and inter-action overhead.

Godot 4.6.3 is used throughout. Linux runs an imported game on Xvfb and llvmpipe. Each Windows cohort uses a separate windows-2022 runner, one release PCK per build, and the matching standard console executable. Timing comparisons apply within each host and cohort. In the tables, each time is the median in milliseconds over that variant's trials.
''')
for cohort in ['first','mount']:
 print('## '+('Four-build scheduling comparison' if cohort=='first' else 'Six-block control mounting comparison')+'\n')
 print('| Host | Preload schedule | Candidate | Action | Baseline | Candidate | Faster blocks |\n|---|---|---|---|---:|---:|---:|')
 names={'return_through_gallery':'Return through Gallery','dialogue_first':'First Dialogue click','dialogue_repeat':'Repeat Dialogue click','return_through_six_tabs':'Return through six tab visits'}
 for row in rows:
  if row['cohort']!=cohort or row['action'] not in names:continue
  print('| '+' | '.join([row['host'],row['schedule'],'controls only' if row['candidate']=='mount' else 'script and controls',names[row['action']],f"{float(row['baseline_ms']):.1f}",f"{float(row['candidate_ms']):.1f}",row['faster_blocks']+'/'+row['blocks']])+' |')
 print()
print('''## Regression coverage

Baseline and all three experimental revisions each passed six creator-process tests with 70 assertions and 85 focused tests with 4,887 assertions on Linux. The rendered Dialogue test exercised reached and unread passages, English and Traditional Chinese, bilingual text at 100%, 125% and 150%, focus retention, scrolling, profile changes and discovery reset. Nine captures per revision had identical RGBA pixels to baseline. The checked Day 7 saves retained their original slot bytes, line, translated labels, keyboard focus and drawer pixels in English and Japanese/English. Timed trials used dummy audio. Native system speech was unavailable on Linux.

## Reproduction

Use a disposable imported checkout containing the recorded revisions. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN, then run bash measure.sh and bash mount/measure.sh sequentially. Run bash checks.sh and bash check-mount.sh for regression verification. The rendered test redirects its output images to a separate folder for each revision. analyze.py reads the Linux and Windows timing logs. check.py verifies test logs, saved-slot checks, image hashes and release receipts. Windows package scripts and workflows are in the two windows/ directories.
''')
for pre,name in [('', 'Four-build Windows run'),('mount/', 'Six-block Windows run')]:
 print('['+name+']('+json.loads((p/(pre+'windows/run.json')).read_text())['url']+')\n')
