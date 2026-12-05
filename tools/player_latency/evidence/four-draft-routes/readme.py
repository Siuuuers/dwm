import csv,json,re
from pathlib import Path
root=Path(__file__).resolve().parent
revs=(root/'revisions').read_text().splitlines()
data={(r['route'],r['host'],r['metric'],r['variant']):float(r['median_ms']) for r in csv.DictReader((root/'summary.csv').open())}
print('# Desktop, dialogue layout and challenge priority together')
print()
print(f'Godot 4.6.3. Baseline is {revs[0]}. The three-draft build {revs[1]} combines #685, #686 and #741. It defers hidden Contacts and Shop theme construction and starts loading the dialogue layout earlier. The four-draft build {revs[2]} adds #742, which asks the background loader to prioritize the challenge panel when an active scene contains an admitted challenge.')
print()
print('On each route each variant ran once in each of six blocks, using all six possible variant orders. Each launch used a clean data directory. Windows used one Windows Server 2022 GitHub Actions runner per route. Linux used the same machine for both routes, with Xvfb and llvmpipe. Both used the compatibility renderer and dummy audio. OS disk caches were left under host management. Compare builds within the same route and platform.')
print()
print('## Player timings')
print()
print('Medians in milliseconds. The app total sums three first-click-to-draw intervals within a process before taking the median. Title, Home and other intervening time are excluded from that total.')
print()
print('| Action | Windows baseline | Three drafts | Four drafts | Linux baseline | Three drafts | Four drafts |')
print('|---|---:|---:|---:|---:|---:|---:|')
for route,metric,label in [
('fresh','new_account_to_caption','Day 1 New Account to opening caption'),
('fresh','open_draw','Day 1 first desktop draw'),
('fresh','contacts_draw','First Contacts draw'),
('fresh','shop_draw','First Shop draw'),
('fresh','minesweeper_draw','First Minesweeper draw'),
('fresh','sum_first_app_draws','Three first app openings, summed'),
('restored','load_to_caption','Day 7 Load to caption'),
('restored','open_1_draw','Day 7 first challenge draw'),
('restored','load_through_first_panel','Day 7 Load through first challenge draw'),
('restored','open_2_draw','Second challenge draw'),
('restored','open_3_draw','Third challenge draw')]:
 vals=[data[route,h,metric,v] for h in ('windows','linux') for v in ('base','three','four')]
 print('| '+label+' | '+' | '.join(f'{x:.1f}' for x in vals)+' |')
print()
print('## Checks and reproduction')
print()
print('The fresh route clicks New Account before runtime readiness, waits for the authored opening caption, uses Check Computer, opens Contacts, Shop and Minesweeper, returns Home between apps, then closes, reopens and closes the desktop. The restored route loads a Day 7 manual save and opens the unstarted challenge three times. Load through the first challenge includes the authored caption reveal and the four process frames before Check Computer. Each process checked caption identity, focus and accessible controls. The challenge checks also compare the rendered panel region across all variants on each host and original slot bytes after quitting.')
print()
gut=(root/'checks/gut.log').read_text()
tests=re.search(r'Passing Tests\s+(\d+)',gut)[1];assert 'All tests passed' in gut
print(f'The four-draft Linux build passed {tests} tests in the bootstrap, title lifetime, Contacts and Shop suites. Separate English and Japanese/English Day 7 checks compared four drawer presentations, focus, labels, rendered regions, caption hashes and manual slot bytes against baseline. Gameplay outside those routes, native assistive technologies and physical device timings remain open.')
print()
print('The CSV files include individual samples, min/median/max for every interval, paired differences and per-process background resource readiness. The windows directories include workflow receipts and exact logs. Six samples per variant limit the precision of small differences.')
print()
print('In a disposable imported checkout containing the revisions above, set HISTORY_GAME, GODOT_BIN, XVFB_BIN and HISTORY_FIXTURE (tests/manual/issuer-title-profile from 95bb4f87). Run bash verify.sh, bash check.sh, then python3 report.py. For Windows, both original workflow commits remain reachable through the evidence commit.')
for route in ('fresh','restored'):
 print('- ['+route.capitalize()+' Windows run]('+json.loads((root/route/'windows/run.json').read_text())['url']+')')
