from pathlib import Path
import json,csv,re
p=Path(__file__).resolve().parent
s=list(csv.DictReader((p/'summary.csv').open()))
def row(host,scope,metric):return next(r for r in s if (r['host'],r['scope'],r['metric'])==(host,scope,metric))
def table(actions):
 print('| Action | Linux baseline → three drafts (ms) | Faster pairs | Windows baseline → three drafts (ms) | Faster pairs |\n|---|---:|---:|---:|---:|')
 for label,scope,metric in actions:
  cells=[label]
  for h in ['linux','windows']:
   r=row(h,scope,metric);cells.extend([f"{float(r['baseline_ms']):.1f} → {float(r['candidate_ms']):.1f}",f"{r['faster_pairs']}/{r['pairs']}"])
  print('| '+' | '.join(cells)+' |')
print('''# First desktop app visits in all six orders

This extends the [earlier three- and four-draft comparison](https://github.com/Siuuuers/dwm/tree/c723703bd501c2adb696f4cad2fb4c4598bcaef0/tools/player_latency/evidence/four-draft-routes) to players who open Minesweeper or Shop first. Baseline is 86604a57. The combined runtime from 3e2b9dae contains #685 and #686, which defer hidden Shop and Contacts theme construction, and #741, which starts loading dialogue layout earlier.

Each fresh English Day 1 process clicks New Account, waits for the authored first caption and opens Computer. It visits Contacts, Shop and Minesweeper for the first time in one of six orders, returning Home between apps. It then closes Computer, reopens it and closes it again. The baseline and combined build each run twice in each order per host, reversing build order for the second pair. Both use Godot 4.6.3, the compatibility renderer and dummy audio. Linux used the same Xvfb/llvmpipe host. Windows release exports ran on the same windows-2022 runner and Godot console binary. Order is balanced; observations for any one exact order are limited to two pairs.

## Player timings

Each interval ends at the first completed frame after the click. The three-app sum includes only the three app opening intervals in that process. Home, title, inter-action gaps and desktop opening are excluded from that sum. The longer sum also includes opening the authored caption, opening the desktop, three Home returns and the first close. It excludes gaps between inputs. The cells show medians by build; faster-pair counts compare the builds within each order and repetition.
''')
table([('New Account to first caption','all','new_account'),('Open desktop','all','desktop'),('Contacts','all','contacts'),('Shop','all','shop'),('Minesweeper','all','minesweeper'),('Three app openings, summed','all','app_draw_sum'),('Three returns Home, summed','all','home_sum'),('First close to reading','all','close'),('All measured intervals from New Account through first close, summed','all','account_through_close_sum')])
print('\n### Does the first app matter?\n')
table([(a.capitalize()+' opened first, three-app sum',a+' first','app_draw_sum') for a in ['contacts','shop','minesweeper']])
print('\n### Individual app when first or later\n')
table([(a.capitalize()+' '+pos,a,pos) for a in ['contacts','shop','minesweeper'] for pos in ['first','later']])
print('''
## Checks

All 24 paired comparisons matched active app, title, Home accessibility label, focused node and every visible button inside the app scroll area, including text, accessibility name, disabled state and keyboard focus mode. Each visit returned to the launcher. The final story line, caption text hash, caption availability and focus matched the opening route. The included raw logs and CSV files preserve every measurement. Click timings stop at engine draw completion; physical device and assistive speech latency remain unmeasured.
''')
for v in ['base','three']:
 t=(p/'checks'/f'{v}.log').read_text()
 assert 'All tests passed' in t and not re.search(r'^(?:SCRIPT ERROR:|ERROR:)',t,re.M)
 print('- '+v+' passed '+re.search(r'Passing Tests\s+(\d+)',t)[1]+' bootstrap, title lifetime, Contacts and Shop tests ('+re.search(r'Asserts\s+(\d+)',t)[1]+' assertions).')
print('\nThe separate Linux Day 7 restore check compared caption line, focus, labels, pixels across four drawer presentations and original save-slot bytes in English and Japanese/English for each build.\n')
print('[Windows release workflow]('+json.loads((p/'windows/run.json').read_text())['url']+')')
print('\nUse a disposable imported baseline checkout with HISTORY_GAME, GODOT_BIN and XVFB_BIN set. Run measure.sh. With HISTORY_FIXTURE set to the Day 7 issuer-title-profile used in the earlier comparison, run check.sh. The windows directory contains the matched release workflow and driver. analyze.py, verify-windows.py and drawer/check.py verify the retained results.')
