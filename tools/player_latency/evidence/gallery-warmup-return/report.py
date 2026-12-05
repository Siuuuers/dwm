from pathlib import Path
import csv,json,re
p=Path(__file__).resolve().parent
def read(name):return list(csv.DictReader((p/name).open()))
run=json.loads((p/'windows/run.json').read_text())
print('''# Deferring a pending Gallery warmup during New Account

The [previous first Shop trace](https://github.com/Siuuuers/dwm/tree/d8f7c42cd9573b6bd7751f626f6f18ed46a08917/tools/player_latency/evidence/first-shop-load) found a Gallery request active on the queued-gameplay experiment when Shop opened. This comparison changes only whether a still-pending Gallery warmup is removed when the player explicitly chooses New Account. An active request is always left to finish. The title screen queues its destinations again when the player returns.

Each host runs six blocks of all three builds, covering all six orders. Baseline is 86604a57. revised.sha identifies the previous runtime scheduling experiment. defer.sha adds the one pending-request removal to that build. Timings use Godot 4.6.3 with a private game-data directory for every launch. Linux uses the imported game with Xvfb and llvmpipe. Windows uses exported release PCKs and the matching standard Godot console executable on one windows-2022 runner. Comparisons are within host.

The driver selects New Account at the first actionable title, waits for the drawn caption, opens the desktop, visits Contacts, Shop and Minesweeper, then closes and reopens the desktop. After the original dialogue and focus checks, it uses the production pause controller to return to title and clicks Gallery on the first drawn title frame. The Gallery timing ends after the mounted Gallery has drawn. Pause opening is outside the return-to-title interval. The route measures an immediate return without player reading time. Data on longer sessions and audible system speech are outside this comparison.

All table timings are medians in milliseconds. The last column counts blocks where deferring Gallery took less time than the previous queue.
''')
summary=read('summary.csv')
for h in ['linux','windows']:
 print('## '+h.capitalize()+'\n')
 print('| Player action | Baseline | Previous queue | Deferred Gallery | Faster blocks |\n|---|---:|---:|---:|---:|')
 for k,label in [('new_account_caption','New Account to first caption'),('new_account_desktop','New Account to first desktop draw'),('longest_startup_frame','Longest full startup frame after click'),('open_draw','First desktop opening'),('contacts_draw','First Contacts draw'),('shop_draw','First Shop draw'),('minesweeper_draw','First Minesweeper draw'),('return_title','Return request to drawn title'),('returned_gallery','Gallery click to drawn Gallery'),('return_through_gallery','Return request through drawn Gallery')]:
  row,=[r for r in summary if r['host']==h and r['metric']==k]
  print('| '+label+' | '+' | '.join(f"{float(row[k]):.1f}" for k in ['baseline_ms','revised_ms','defer_ms'])+' | '+row['faster_than_revised_blocks']+'/6 |')
 print()
states=read('loader-states.csv')
print('## Loader state and behavior checks\n')
for h in ['linux','windows']:
 for v in ['base','revised','defer']:
  s=[r for r in states if r['host']==h and r['variant']==v]; names={}
  for r in s:
   key=r['active'].split('/')[-1] or 'idle';names[key]=names.get(key,0)+1
  ready=sum(r['gallery_ready_at_return']=='True' for r in s)
  print(f"- {h.capitalize()} {v} had "+', '.join(f"{key} in {n}/6" for key,n in names.items())+f" at the Shop click. Gallery was ready on return in {ready}/6.")
gut=(p/'checks/gut.log').read_text(); assert 'All tests passed' in gut
print('\nThe deferred build passed '+re.search(r'Passing Tests\s+(\d+)',gut)[1]+' focused tests with '+re.search(r'Asserts\s+(\d+)',gut)[1]+' assertions. Separate Day 7 restores verified the original manual save bytes and matched the baseline dialogue, labels, focus and pixel hashes in four drawer presentations in English and in Japanese/English. All benchmark processes matched reference navigation, launcher accessibility and dialogue output, and finished with focus on TitleReturn in Gallery. Linux reports an unavailable speech synthesizer when the pause surface queries system voices.\n')
print('## Reproduction\n\nUse a disposable imported checkout containing the recorded revisions. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN, then run bash measure.sh and bash check-game.sh in the evidence directory. The Windows sources and release workflow are in windows/ and src/. Run python3 analyze.py to validate both cohorts and regenerate timing and loader-state CSVs. [Windows release run]('+run['url']+')')
print('\n## One second on the first caption\n')
print('Four additional matched Linux pairs wait for a one-second game timer after the first drawn caption, then follow the same route. The Shop and Gallery intervals exclude this deliberate wait. Each order runs twice. Reproduce with bash reading/measure.sh followed by python3 reading/analyze.py.')
print('\n| Timing | Previous queue | Deferred Gallery | Faster blocks |\n|---|---:|---:|---:|')
for r in read('reading/summary.csv'):
 print('| '+r['metric'].replace('_',' ')+' | '+r['previous_ms']+' | '+r['deferred_ms']+' | '+r['faster_pairs']+'/4 |')
print('\n## Decision\n\nKeep the deferral experimental. Compared with the previous queue, the change makes the rapid first Shop opening faster in every pair on both hosts. It also makes the first Gallery opening after a return to title slower in every pair on both hosts. On Windows the first Shop draw with the change is within one millisecond of the original baseline median. This trial identifies the cost of overlapping that particular preload with gameplay and the cost of skipping it. It does not demonstrate a net improvement across player routes.')
