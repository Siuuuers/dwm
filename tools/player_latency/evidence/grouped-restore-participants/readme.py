import csv,json,re
from pathlib import Path
r=Path(__file__).resolve().parent
rows={(x['route'],x['host'],x['metric']):x for x in csv.DictReader((r/'summary.csv').open())}
print('''# Grouping required restore participant scripts at startup

Baseline 86604a57 requests eight required restore participant scripts separately in Godot's background loading queue. Each request can finish before the main loop observes completion. The candidate requests one script that references the same eight participants. ApplicationBootstrap instantiates them in the original order with the same service arguments. The group still loads after the first drawn title. No authored waits, animation speeds, save formats or restore transactions changed.

## First New Account click

The table shows milliseconds per process, summarized as medians. The last column counts pairs for which the candidate interval was shorter. Each host and build format uses its own baseline and candidate. A source checkout and exported Windows package have different script formats.

| Engine and data | Interval | Baseline | Grouped | Median paired change | Faster pairs |
|---|---|---:|---:|---:|---:|''')
def item(route,h,m,label,host):
    x=rows[route,h,m]
    return f"| {host} | {label} | {float(x['baseline_ms']):,.1f} | {float(x['grouped_ms']):,.1f} | {float(x['median_paired_change_ms']):+.1f} | {x['faster_pairs']}/{x['pairs']} |"
for route,h,host in [('fresh','linux','Linux checkout'),('fresh','windows','Windows checkout'),('pack','windows','Windows release PCK')]:
    for m,label in [('participant_request_intervals','Restore scripts active in loader'),('click_to_ready','Click to observed runtime readiness'),('click_to_caption','Click to drawn caption'),('engine_uptime_at_caption','Engine uptime at drawn caption'),('longest_frame_interval','Longest interval between process frames'),('p95_frame_interval','95th percentile process-frame interval')]:
        print(item(route,h,m,label,host))
print('''
## Existing Day 7 manual save

Log In is pressed on the first enabled title frame before runtime readiness. Once the save drawer draws, the driver selects the occupied slot and confirms Load, waits for the saved caption to fully reveal, then opens and closes the challenge three times.

| Engine and data | Interval | Baseline | Grouped | Median paired change | Faster pairs |
|---|---|---:|---:|---:|---:|''')
for h in ['linux','windows']:
    for m,label in [('login_to_drawer','Log In to first drawn save drawer'),('login_to_caption','Log In to revealed saved caption'),('load','Load to revealed saved caption'),('challenge_draw_1','First challenge draw')]:
        print(item('restore',h,m,label,h.capitalize()+' checkout'))
print('''
## Coverage and limitations

These runs use Godot 4.6.3 standard, compatibility rendering and dummy audio. Linux uses Xvfb and llvmpipe. Each Windows cohort uses one windows-2022 runner. Each launch has a private data directory. Disk caches remain under host management. For fresh New Account each of twelve pairs runs both revisions with the first position balanced and shuffled in advance. For Log In the first six pair orders give three starts to each variant. Results include every successful process in each cohort. Paired differences subtract baseline from candidate. Summary.csv includes descriptive bootstrap intervals from 10,000 resamples of the within-pair differences.

The driver samples the loader at the process-frame boundary, before and after an ordinary title click. The participant interval sums observed frames with one of the eight participant requests active or with the grouped request active. It includes dependency loading and time until completion is observed. These timings are wall-clock observations. Frame intervals cover the New Account click through the first post-draw after reading-history admission. The longest and 95th-percentile intervals omit the two partial frame intervals at the measurement boundaries. Physical input-to-display latency and native speech were outside this test.

The fresh route then opens Contacts, Shop and Minesweeper, returns Home after each, and closes and reopens the desktop. Logs check all six launcher controls, accessible labels, focus, app state, and the caption ID and text hash. The Day 7 route checks challenge state, focus, a rendered panel region and manual slot bytes. Additional restore checks compare four Save drawer presentations in English and Japanese/English against baseline.
''')
gut=(r/'checks/gut.log').read_text()
t=re.search(r'Passing Tests\s+(\d+)',gut)[1];n=re.search(r'Asserts\s+(\d+)',gut)[1]
print(f'The bootstrap, title, restore participant, run isolation and cold rollback suites passed {t} tests and {n} assertions on the candidate.')
print('''
## Reproduction

Set HISTORY_GAME to a disposable imported checkout containing both commits in revisions. Set GODOT_BIN and XVFB_BIN, and point HISTORY_FIXTURE at tests/manual/issuer-title-profile from 95bb4f87. Run verify.sh, restore/verify.sh, check-tests.sh and check-save.sh using Bash. Run python3 restore-check/check.py and python3 report.py to validate the logs. The packaging workflow exports the Windows Desktop release preset for each revision and runs the same external driver against the PCK with the matching standard desktop engine. It records executable and PCK hashes. The Windows workflows and original source-file inputs are reachable from the evidence commit.
''')
for d,label in [(r,'Fresh Windows checkout'),(r/'restore','Restored Windows checkout'),(r/'pack','Fresh Windows release PCK')]:
    print('- ['+label+']('+json.loads((d/'windows/run.json').read_text())['url']+')')
print('''
## Frame timing and shutdown

On Windows release data the first caption arrived sooner in all twelve pairs. The median of the per-process longest frame intervals moved from 244.3 to 248.0 ms. The 95th-percentile interval moved from 16.5 to 24.7 ms. Frame-counts.csv also records full frame counts and counts over fixed thresholds, since the number of frames within the timed startup changes between revisions.

Two Linux processes per revision quit through ApplicationBootstrap while Godot reported an active participant request. In all four processes the loader entered its closing phase, drained the active request and emptied the pending queue. The original manual slot bytes were verified after exit. See quit/verify.sh.
''')
