import csv,json,re
from pathlib import Path
r=Path(__file__).resolve().parent
m={(x['cohort'],x['host'],x['metric']):x for x in csv.DictReader((r/'summary.csv').open())}
def row(c,h,k,label):
    x=m[c,h,k]
    print(f"| {h.capitalize()} | {label} | {float(x['control_median']):.1f} | {float(x['candidate_median']):.1f} | {float(x['paired_change']):+.1f} | {x['lower_pairs']}/{x['pairs']} |")
print('''# New Account startup and Dialogic script loading

Each cohort opens New Account on the first enabled title frame before runtime readiness, observes the drawn caption, then opens the desktop, visits Contacts, Shop and Minesweeper, returns Home after each, closes, reopens and closes the desktop. Every process gets its own game-data directory. Linux uses a Godot 4.6.3 source checkout with Xvfb and llvmpipe. Windows uses the same standard Godot engine version with the Windows release PCK, the compatibility renderer and dummy audio. Each Windows cohort runs on its own windows-2022 machine. Compare variants within cohort and host.

## What occupies the Dialogic initialization frame

The profile cohort starts at 717d17c9 (#743). Six runs insert per-script memory timestamps around load() and new(), alternating with six runs without diagnostic changes. All 27 module indexers and 22 event-cache scripts are retained in per-script.csv. New() time excludes appending to the output array. Source checkout and Windows release packages enumerate modules in different orders. The most expensive indexer read was the first on each platform.

| Host | First indexer | First load | All 27 indexer loads | All 27 constructors | All 22 event loads | All 22 constructors |
|---|---|---:|---:|---:|---:|''')
calls=list(csv.DictReader((r/'per-script.csv').open()))
for h in ['linux','windows']:
    path=next(x['path'] for x in calls if x['host']==h and x['type']=='util' and x['ordinal']=='1' and x['cohort']=='profile')
    print('| '+h.capitalize()+' | '+path.split('/')[-2]+' | '+' | '.join(f"{float(m['profile',h,k]['candidate_median']):.2f} ms" for k in ['util_first_load_ms','util_load_ms','util_construct_ms','res_load_ms','res_construct_ms'])+' |')
print('''
## Scheduling experiment

The second six-pair cohort uses the same probes on both revisions. In the control, the loader had a pending GalleryScene.tscn request active while attaching the fifth runtime owner, Dialogic. The experiment deferred starting the next pending request once the required resources were ready and resumed the queue when wiring started. The loader was idle through attachment in all candidate runs. The script load and construction order matched across variants on each host. Wall-clock loading includes contention, dependencies and engine scheduling. These traces do not isolate a particular internal engine lock.

| Host | Interval in ms | Control | Deferred | Median paired change | Shorter pairs |
|---|---|---:|---:|---:|---:|''')
for h in ['windows','linux']:
    for k,label in [('util_first_load_ms','First indexer load'),('dialogic_ready_ms','Dialogic initialization'),('event_cache_ms','Build event cache'),('click_to_drawn_caption_ms','New Account through caption')]:row('scheduling',h,k,label)
print('''
## Candidate against 86604a57

The implementation tested for gameplay only defers pending requests when New Account is prioritized, the runtime resource set is ready and the required nodes are being attached. StartupLoader keeps the queued paths, continues its normal owner installation and resumes the queue at wiring. A subsequent Settings priority request clears the New Account preference. The candidate keeps the existing cache and in-flight request ownership. It uses the original eight individual restore participant requests from 86604a57. Twelve pairs per host run uninstrumented gameplay code. A driver observes loader state and process-frame times.

| Host | Interval in ms | Baseline | Candidate | Median paired change | Shorter pairs |
|---|---|---:|---:|---:|---:|''')
for h in ['windows','linux']:
    for k,label in [('click_to_drawn_caption_ms','New Account through first caption'),('engine_uptime_at_drawn_caption_ms','Engine uptime at first caption'),('four_owners_longest_frame_ms','Frame during Dialogic attachment'),('title_exit_frame_ms','Frame crossing title exit'),('longest_frame_ms','Longest full process-frame interval'),('p95_ms','95th-percentile interval'),('open_draw_ms','First desktop draw'),('contacts_draw_ms','First Contacts draw')]: row('candidate',h,k,label)
print('''
The frame during attachment is identified using loader samples: their midpoint reports four runtime owners attached, immediately before attaching the fifth. In the diagnostic cohorts that full frame encloses the timestamped Dialogic initialization call. Process-frame timing excludes the two partial intervals at the measurement boundaries. Pointer-to-draw timings omit human deliberation and physical display scanout. OS disk caches stay under host management.

## Regression checks''')
s=(r/'new-account/checks/gut.log').read_text()
print('\nThe Linux candidate passed '+re.search(r'Passing Tests\s+(\d+)',s)[1]+' focused tests and '+re.search(r'Asserts\s+(\d+)',s)[1]+' assertions. The added tests check required load completion, owner installation, resumption at wiring and switching title priority to Settings. Four Day 7 Save drawer visits in English and Japanese/English matched baseline caption hashes, labels, focus, slot state and rendered regions. The manual save bytes matched after exit. Extra saved-title keyboard checks opened and closed Settings and Log In and verified return focus. Native speech remains unmeasured on this runner.')
print('''
For reproduction use a disposable, imported checkout containing the commits listed in each revisions file. Set HISTORY_GAME, GODOT_BIN, XVFB_BIN and HISTORY_FIXTURE (tests/manual/issuer-title-profile at 95bb4f87). Use Bash to run verify.sh in each cohort. Run new-account/check-tests.sh, new-account/check-save.sh, python3 new-account/restore-check/check.py and new-account/destinations/check.sh. Run report.py with reference.log as its argument. The windows directories contain the matching export workflows, executable and PCK receipts and process logs. All startup samples checked the opening caption ID, text hash, six visible launcher controls, accessible labels, app surfaces and focus. Other hardware, authored routes and native assistive technologies remain outside these measurements.
''')
for d,label in [(r,'Per-script profile'),(r/'quiet','Scheduling experiment'),(r/'new-account','New Account candidate')]:
    print('- ['+label+' Windows release PCK comparison]('+json.loads((d/'windows/run.json').read_text())['url']+')')
print('''
## New Account through the first visible desktop

The narrower scheduling change above consistently delayed the first Check Computer click. This additional comparison keeps the queue on hold through wiring and requests the existing gameplay background list with priority when runtime readiness is published for New Account. Deferred title resources stay queued. Each machine ran all three versions once in each of six blocks, using all six possible orderings. The driver records a single wall-clock interval from the New Account press to the first drawn desktop; it does not add independent medians. “Attach only” is the same production candidate as in the twelve-pair experiment. “Gameplay first” is the revised scheduling.

| Host | Metric in ms | Baseline | Attach only | Gameplay first | Gameplay first faster than baseline |
|---|---|---:|---:|---:|---:|''')
z={(x['host'],x['metric']):x for x in csv.DictReader((r/'desktop-summary.csv').open())}
for h in ['windows','linux']:
    for k,label in [('dialogic_attachment_frame_ms','Frame during Dialogic attachment'),('title_exit_frame_ms','Title exit frame'),('click_to_caption_ms','New Account through caption'),('open_draw_ms','First desktop click to draw'),('click_to_desktop_ms','New Account through first desktop draw'),('engine_uptime_at_desktop_ms','Engine uptime at first desktop draw'),('contacts_draw_ms','First Contacts draw'),('shop_draw_ms','First Shop draw'),('minesweeper_draw_ms','First Minesweeper draw')]:
        x=z[h,k];print(f"| {h.capitalize()} | {label} | {float(x['baseline']):.1f} | {float(x['attach_only']):.1f} | {float(x['gameplay_first']):.1f} | {x['faster_blocks']}/6 |")
s=(r/'desktop/checks/gut.log').read_text()
print('\nThe revised implementation passed '+re.search(r'Passing Tests\s+(\d+)',s)[1]+' focused tests and '+re.search(r'Asserts\s+(\d+)',s)[1]+' assertions. Its Day 7 restore and early title destination checks were repeated separately. Run desktop/verify.sh, desktop/check-tests.sh, desktop/check-save.sh and desktop/destinations/check.sh to repeat these comparisons. through-desktop.py validates the three-build logs. The desktop-readiness file records whether each background resource was loaded before Check Computer.')
print('\n[Three-build Windows release comparison]('+json.loads((r/'desktop/windows/run.json').read_text())['url']+')')
print("""
## Decision

Keep both scheduling changes experimental. The revised queue reduced the Dialogic attachment frame in all six matched blocks on each host. Median time from New Account to the drawn desktop fell from 2546 to 2474 ms on Linux (four blocks faster) and rose from 1649 to 1685 ms on Windows (one block faster). The first Shop draw regressed in all six blocks on each host, from 174 to 265 ms on Linux and from 90 to 137 ms on Windows. The longest Windows startup frame also increased in every block. These results do not support shipping either change as an end-to-end improvement.
""")
