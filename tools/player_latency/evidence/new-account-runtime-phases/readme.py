from pathlib import Path
import csv,json,re
r=Path(__file__).resolve().parent
def csvrows(name):return list(csv.DictReader((r/name).open()))
a={(x['host'],x['metric']):x for x in csvrows('summary.csv')}
b={(x['route'],x['host'],x['metric']):x for x in csvrows('demand-summary.csv')}
def pair(x,f1,f2):
    return f"{float(x[f1]):,.1f} → {float(x[f2]):,.1f}"
print('''# First-click New Account, startup phases and optional pause screens

This repeats the early Day 1 comparison between baseline 86604a57 and the combined #685, #686, #741 and #742 build b27b5d0a. The previous six-block Linux comparison put the four-draft median 117 ms above baseline. Here twelve adjacent process pairs per host alternated which revision ran first, with six pairs per ordering, shuffled using seed 743. The driver sampled StartupLoader once per process frame and recorded changes in memory from button press through first drawn caption. The game code in this comparison is uninstrumented.

## New Account timing

Median milliseconds from the same route on the same host. Each row is measured independently. Engine uptime is the Godot tick counter and omits OS process creation.

| Interval | Windows baseline → four drafts | Linux baseline → four drafts |
|---|---:|---:|''')
for key,label in [('engine_ticks_at_click','Engine uptime at click'),('click_to_runtime_observed_ready','Click to observed runtime readiness'),('active_DialogicBridge.gd','DialogicBridge request active'),('active_GameState.gd','GameState request active'),('active_SceneRouter.gd','SceneRouter request active'),('three_active_requests','Three request intervals summed per process'),('ready_to_title_exit_observed','Readiness to observed title exit'),('title_exit_to_drawn_caption','Title exit to drawn caption'),('click_to_drawn_caption','Click to drawn caption'),('engine_ticks_at_drawn_caption','Engine uptime at drawn caption')]:
    print('| '+label+' | '+' | '.join(pair(a[h,key],'baseline_median_ms','four_draft_median_ms') for h in ['windows','linux'])+' |')
print()
for h in ['windows','linux']:
    x=a[h,'click_to_drawn_caption']
    print(f"- {h.capitalize()} median paired difference was {float(x['median_paired_change_ms']):+.1f} ms. The draft was slower in {x['slower_pairs_of_12']} of twelve pairs. The descriptive 95% paired bootstrap interval was {float(x['bootstrap_95_low_ms']):+.1f} to {float(x['bootstrap_95_high_ms']):+.1f} ms.")
print('''
Active request intervals include dependency loading, other frame work, and the time until Godot observes completion. They are wall-clock observations rather than exclusive CPU samples. A transition between two frames can be missed. The bootstrap performs the same intentional title and caption timing as the game. Focus, all six launcher controls, three app visits and the final caption ID and hash were compared in every process.

## On-demand pause host experiment

The separate prototype compares original 86604a57 with first-use loading of the two optional PackedScene resources held by ProductionPauseController, BackupApp.tscn and SettingsApp.tscn. Its construction and mounting calls still use the same scenes and entry points. The hypothesis was that some SceneRouter startup time is spent loading screens the player has yet to visit. These timings use the original game and prototype on a separate runner per Windows route. Each route uses six process pairs on both platforms. Baseline and prototype runs alternate which revision starts each two-pair block.

| Day 1 interval | Windows baseline → prototype | Linux baseline → prototype |
|---|---:|---:|''')
for route,metric,label in [('save','click_to_first_caption','New Account to caption, Save cohort'),('save','open_ms_1','Save click to first drawer draw'),('save','click_through_first_action','New Account through first drawer draw'),('settings','click_to_first_caption','New Account to caption, Settings cohort'),('settings','draw_1','Settings click to first Settings draw'),('settings','click_through_first_action','New Account through first Settings draw')]:
    print('| '+label+' | '+' | '.join(pair(b[route,h,metric],'baseline_ms','prototype_ms') for h in ['windows','linux'])+' |')
print()
print('The end-to-end timing includes the authored caption reveal and four frames before the first action. Save checks compare four drawer openings and per-slot buttons, accessible names, focus and region hashes. Settings checks compare three openings, seven category IDs, focus, accessible names and rendered regions, then return to the original caption. A fresh profile begins empty. This experiment does not exercise writing a manual save. Linux Settings emitted its existing unavailable speech synthesizer diagnostic on both revisions. Physical displays and system speech were not timed.')
print()
print('## Deferring only the backup drawer')
print()
print('This narrower prototype retains the settings preload. Each route has its own matched baseline and prototype pairs. Times below use six launches per revision, route and platform.')
print()
print('| Interval | Windows baseline → backup-only | Linux baseline → backup-only |')
print('|---|---:|---:|')
for route,key,title in [('backup_only_save','click_to_first_caption','New Account to caption, Save cohort'),('backup_only_save','open_ms_1','First Save draw'),('backup_only_save','click_through_first_action','New Account through first drawer draw'),('backup_only_settings','click_to_first_caption','New Account to caption, Settings cohort'),('backup_only_settings','draw_1','First Settings draw'),('backup_only_settings','click_through_first_action','New Account through first Settings draw')]:
    print('| '+title+' | '+' | '.join(pair(b[route,h,key],'baseline_ms','prototype_ms') for h in ['windows','linux'])+' |')
print()
print('All observed functional checks in both prototype comparisons matched baseline, including focus, rendered regions and accessible labels. Separate restored Day 7 checks compared English and Japanese/English captions and four drawer states against baseline, and verified the original manual save bytes. The CSVs include paired differences. A difference between two independent medians can disagree with the median of the six within-pair differences.')
print()
print('## Interpretation')
print()
print('The earlier 117 ms Linux startup difference did not repeat consistently. Each host split evenly between faster and slower New Account launches. Runtime resource loading accounts for much of the time spent waiting, including the dialogue bridge, game state and scene router. The sampled phases do not establish a specific source-code regression.')
print()
for route,k,label in [('save','click_through_first_action','Both deferred, New Account through Save'),('settings','draw_1','Both deferred, first Settings click'),('backup_only_save','click_through_first_action','Backup alone deferred, New Account through Save'),('backup_only_settings','click_through_first_action','Backup alone deferred, New Account through Settings')]:
    parts=[]
    for h in ('windows','linux'):
        x=b[route,h,k]
        parts.append(f"{h.capitalize()} {float(x['median_paired_change_ms']):+.1f} ms ({x['faster_pairs_of_6']}/6 faster)")
    print('- '+label+'. '+', '.join(parts)+'.')
print()
print('Both prototypes remain measurement branches. The two-scene version shifted some work into the first Settings click. Deferring the backup drawer alone did not provide a consistent improvement across both routes and platforms.')
gut=(r/'checks/gut.log').read_text()
print('\nThe prototype passed '+re.search(r'Passing Tests\s+(\d+)',gut)[1]+' Linux tests across bootstrap, title, production pause and pause surface suites.')
print('''
## Reproduction

Use a disposable imported checkout, Godot 4.6.3 standard, the compatibility renderer and dummy audio. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN. The Linux driver uses a private game-data directory and a fresh Xvfb instance per launch. Use Bash to run verify.sh at the top level, then in deferred, settings, backup-only-save and backup-only-settings. Run check-tests.sh and check-narrow.sh for the regression checks. For Day 7, point HISTORY_FIXTURE at tests/manual/issuer-title-profile from 95bb4f87. Run report.py and report-demand.py to validate state and regenerate CSVs. Exact Windows workflows and raw process logs are included. The respective workflow commits contain the runnable Windows inputs. Compare variants within a cohort and platform.
''')
for d in [r,r/'deferred',r/'settings',r/'backup-only-save',r/'backup-only-settings']:
    print('- ['+('Startup phases' if d==r else d.name.title())+' Windows run]('+json.loads((d/'windows/run.json').read_text())['url']+')')
