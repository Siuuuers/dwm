import csv,json
from pathlib import Path
r=Path(__file__).resolve().parent
def records(name):return list(csv.DictReader((r/name).open()))
m={(x['cohort'],x['host'],x['metric']):x for x in records('experiment-summary.csv')}
st={(x['cohort'],x['host'],x['stage']):x for x in records('attach-summary.csv')}
print('''# Frame intervals from New Account to the first caption

The existing twelve-pair Windows release PCK comparison between 86604a57 and PR #743 measured 2,046 → 1,966 ms from click to first caption. The 95th-percentile process-frame interval increased from 16.5 to 24.7 ms. This report reconstructs the individual frame intervals in the original 24 launches, adds timing inside Dialogic initialization and title exit, and tests adding PR #741 to #743.

## How many longer frames occurred?

Every Windows PCK launch had exactly three full frame intervals over 33⅓ ms, two over 100 ms and one over 200 ms. Counts above 50 ms increased from two to three in three pairs and matched in the other nine. The longest interval in every process overlapped the observed title exit. The other interval above 100 ms occurred when the loader last reported four installed runtime owners. No interval above 100 ms overlapped an active restore-participant request at its midpoint.

The grouped build completed the route in fewer process frames in all twelve pairs (medians 103.5 → 98). In ten pairs, nearest-rank p95 then selected a higher-ranked long interval. Using the baseline rank for both builds gives 16.51 → 16.58 ms (median within-pair difference −0.02 ms). The observed p95 and adjusted rank answer different questions. The longest interval still increased from 244.3 to 248.0 ms across medians. Matched pairs and fixed-threshold counts are included for both checkout cohorts as well.

## Inside the two long frames

Timing probes on #743 recorded engine ticks in memory during startup. Six launches per diagnostic variant alternated with six uninstrumented launches per host. Windows checkout and Windows release PCK results come from separate runner allocations. The release PCK trace also recorded narrative startup markers. The table reports the observed wall time in each span; nested durations overlap.

| Data | Frame containing Dialogic initialization | Dialogic initialization | Discover and construct module indexers | Build the event cache |
|---|---:|---:|---:|---:|''')
for cohort,h,label in [('attach','windows','Windows checkout'),('transition','windows','Windows release PCK'),('transition','linux','Linux checkout')]:
    print('| '+label+' | '+' | '.join(f"{float(st[cohort,h,k]['median_ms']):.1f} ms" for k in ['Frame containing Dialogic ready','Dialogic ready','indexers','event_cache'])+' |')
print()
print('The frame that crossed the title exit also included several operations. The table lists the largest median overlaps between consecutive trace markers and that specific frame in the Windows release PCK. Each marker starts an interval that ends at the next marker. The session-ready interval includes presentation and time until the driver observed the drawn caption.')
print()
rows=sorted((x for x in records('transition-summary.csv') if x['host']=='windows'),key=lambda x:float(x['median_ms']),reverse=True)
print('| Preceding marker | Median overlap |');print('|---|---:|')
for x in rows[:7]:print(f"| {x['preceding_marker']} | {float(x['median_ms']):.1f} ms |")
print('''
## Adding the existing layout warmup

The baseline for this comparison is #743 (717d17c9). The candidate adds #741 (cef8e4fd), a one-line change that requests the default dialogue layout first among optional resources after runtime readiness. Both builds use ordinary game code. Each route clicks the first available New Account button and continues through Contacts, Shop, Minesweeper and return to the opening caption. This compares the effect of combining existing drafts. Results do not establish how the combination performs across all saves and languages.

| Data | Interval | #743 median | With #741 | Median within-pair change | Shorter pairs |
|---|---|---:|---:|---:|---:|''')
for h,label in [('windows','Windows release PCK'),('linux','Linux checkout')]:
    for k,desc in [('click_to_drawn_caption_ms','Click to first caption'),('engine_uptime_at_caption_ms','Engine uptime at first caption'),('title_exit_frame_ms','Frame overlapping title exit'),('max_frame_ms','Longest frame'),('p95_ms','95th-percentile interval'),('open_draw_ms','First desktop draw')]:
        x=m['layout',h,k]
        print(f"| {label} | {desc} | {float(x['baseline_median']):.1f} ms | {float(x['candidate_median']):.1f} ms | {float(x['paired_change']):+.1f} ms | {x['smaller_pairs']}/{x['pairs']} |")
print('''
The combined build did not shorten the title-exit interval consistently on Windows (5/12 shorter). The interval increased in eight of twelve Linux pairs. This evidence leaves the two drafts separate.

## Measurement and verification

All observations use Godot 4.6.3 compatibility rendering and dummy audio. Linux uses Xvfb and llvmpipe. Each Windows PCK workflow exported both revisions with the repository’s Windows Desktop release preset and checked that the player executable hashes matched. Each pair ran on one host with a private data directory per process. The first position was balanced across revisions. The diagnostic logs validate the caption ID and hash, launcher roles, keyboard focus and three app visits against the same baseline. The combined build passed the same 35 focused tests (345 assertions), and four English and Japanese/English drawer presentations matched baseline, including original Day 7 manual slot bytes.

These are process-frame intervals on cloud machines. The two partial intervals at the click and first draw are omitted. The operating system, driver and engine can all contribute to a long interval. Loader phase and active path are sampled once per frame. The title-exit time is checked explicitly within each interval. Neither the directory name of the active background request nor the timing of a marker alone establishes exclusive CPU use. Physical input latency, native speech and display scanout remain unmeasured.

For the original raw traces use the grouped-restore-participants evidence at revision 44a792b9. Run report.py with that evidence directory as its argument. Run diagnose.py with the same argument after running the fresh observations. The folders at the top level, transition and layout contain the Linux drivers and matching Windows workflow receipts. Each verify.sh expects HISTORY_GAME, GODOT_BIN and XVFB_BIN and uses a disposable, imported checkout with both revisions available. For layout/check-save.sh use HISTORY_FIXTURE from tests/manual/issuer-title-profile at 95bb4f87.
''')
for d in [r,r/'transition',r/'layout']:
 print('- ['+('Attachment timing' if d==r else d.name.capitalize())+' workflow]('+json.loads((d/'windows/run.json').read_text())['url']+')')
