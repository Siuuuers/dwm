# First-click New Account, startup phases and optional pause screens

This repeats the early Day 1 comparison between baseline 86604a57 and the combined #685, #686, #741 and #742 build b27b5d0a. The previous six-block Linux comparison put the four-draft median 117 ms above baseline. Here twelve adjacent process pairs per host alternated which revision ran first, with six pairs per ordering, shuffled using seed 743. The driver sampled StartupLoader once per process frame and recorded changes in memory from button press through first drawn caption. The game code in this comparison is uninstrumented.

## New Account timing

Median milliseconds from the same route on the same host. Each row is measured independently. Engine uptime is the Godot tick counter and omits OS process creation.

| Interval | Windows baseline → four drafts | Linux baseline → four drafts |
|---|---:|---:|
| Engine uptime at click | 2,429.8 → 2,424.0 | 2,361.0 → 2,355.7 |
| Click to observed runtime readiness | 2,029.7 → 2,009.4 | 2,069.6 → 2,135.4 |
| DialogicBridge request active | 527.8 → 504.2 | 483.1 → 545.0 |
| GameState request active | 271.9 → 271.6 | 283.9 → 290.9 |
| SceneRouter request active | 336.6 → 336.9 | 403.8 → 365.9 |
| Three request intervals summed per process | 1,136.7 → 1,120.3 | 1,167.8 → 1,189.5 |
| Readiness to observed title exit | 93.3 → 79.9 | 93.3 → 99.8 |
| Title exit to drawn caption | 205.3 → 212.8 | 227.6 → 231.5 |
| Click to drawn caption | 2,336.8 → 2,321.2 | 2,407.8 → 2,480.1 |
| Engine uptime at drawn caption | 4,759.8 → 4,789.5 | 4,760.5 → 4,796.3 |

- Windows median paired difference was +7.6 ms. The draft was slower in 6 of twelve pairs. The descriptive 95% paired bootstrap interval was -42.3 to +69.8 ms.
- Linux median paired difference was +19.9 ms. The draft was slower in 6 of twelve pairs. The descriptive 95% paired bootstrap interval was -84.3 to +128.6 ms.

Active request intervals include dependency loading, other frame work, and the time until Godot observes completion. They are wall-clock observations rather than exclusive CPU samples. A transition between two frames can be missed. The bootstrap performs the same intentional title and caption timing as the game. Focus, all six launcher controls, three app visits and the final caption ID and hash were compared in every process.

## On-demand pause host experiment

The separate prototype compares original 86604a57 with first-use loading of the two optional PackedScene resources held by ProductionPauseController, BackupApp.tscn and SettingsApp.tscn. Its construction and mounting calls still use the same scenes and entry points. The hypothesis was that some SceneRouter startup time is spent loading screens the player has yet to visit. These timings use the original game and prototype on a separate runner per Windows route. Each route uses six process pairs on both platforms. Baseline and prototype runs alternate which revision starts each two-pair block.

| Day 1 interval | Windows baseline → prototype | Linux baseline → prototype |
|---|---:|---:|
| New Account to caption, Save cohort | 2,421.2 → 2,364.9 | 2,435.1 → 2,383.1 |
| Save click to first drawer draw | 39.5 → 40.0 | 56.1 → 52.0 |
| New Account through first drawer draw | 2,531.4 → 2,470.3 | 2,580.2 → 2,524.0 |
| New Account to caption, Settings cohort | 2,161.7 → 2,105.6 | 2,443.1 → 2,345.1 |
| Settings click to first Settings draw | 201.0 → 210.0 | 279.3 → 297.8 |
| New Account through first Settings draw | 2,425.8 → 2,374.7 | 2,793.4 → 2,719.7 |

The end-to-end timing includes the authored caption reveal and four frames before the first action. Save checks compare four drawer openings and per-slot buttons, accessible names, focus and region hashes. Settings checks compare three openings, seven category IDs, focus, accessible names and rendered regions, then return to the original caption. A fresh profile begins empty. This experiment does not exercise writing a manual save. Linux Settings emitted its existing unavailable speech synthesizer diagnostic on both revisions. Physical displays and system speech were not timed.

## Deferring only the backup drawer

This narrower prototype retains the settings preload. Each route has its own matched baseline and prototype pairs. Times below use six launches per revision, route and platform.

| Interval | Windows baseline → backup-only | Linux baseline → backup-only |
|---|---:|---:|
| New Account to caption, Save cohort | 2,422.2 → 2,380.2 | 2,531.8 → 2,536.9 |
| First Save draw | 38.3 → 38.9 | 57.7 → 53.9 |
| New Account through first drawer draw | 2,524.4 → 2,481.9 | 2,671.9 → 2,663.5 |
| New Account to caption, Settings cohort | 2,868.4 → 2,849.1 | 2,320.3 → 2,425.0 |
| First Settings draw | 285.0 → 278.2 | 276.0 → 269.0 |
| New Account through first Settings draw | 3,213.0 → 3,191.4 | 2,678.9 → 2,786.3 |

All observed functional checks in both prototype comparisons matched baseline, including focus, rendered regions and accessible labels. Separate restored Day 7 checks compared English and Japanese/English captions and four drawer states against baseline, and verified the original manual save bytes. The CSVs include paired differences. A difference between two independent medians can disagree with the median of the six within-pair differences.

## Interpretation

The earlier 117 ms Linux startup difference did not repeat consistently. Each host split evenly between faster and slower New Account launches. Runtime resource loading accounts for much of the time spent waiting, including the dialogue bridge, game state and scene router. The sampled phases do not establish a specific source-code regression.

- Both deferred, New Account through Save. Windows -61.1 ms (5/6 faster), Linux +29.4 ms (3/6 faster).
- Both deferred, first Settings click. Windows +8.2 ms (1/6 faster), Linux -6.0 ms (3/6 faster).
- Backup alone deferred, New Account through Save. Windows -75.6 ms (5/6 faster), Linux +22.5 ms (3/6 faster).
- Backup alone deferred, New Account through Settings. Windows -42.0 ms (5/6 faster), Linux +77.7 ms (2/6 faster).

Both prototypes remain measurement branches. The two-scene version shifted some work into the first Settings click. Deferring the backup drawer alone did not provide a consistent improvement across both routes and platforms.

The prototype passed 72 Linux tests across bootstrap, title, production pause and pause surface suites.

## Reproduction

Use a disposable imported checkout, Godot 4.6.3 standard, the compatibility renderer and dummy audio. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN. The Linux driver uses a private game-data directory and a fresh Xvfb instance per launch. Use Bash to run verify.sh at the top level, then in deferred, settings, backup-only-save and backup-only-settings. Run check-tests.sh and check-narrow.sh for the regression checks. For Day 7, point HISTORY_FIXTURE at tests/manual/issuer-title-profile from 95bb4f87. Run report.py and report-demand.py to validate state and regenerate CSVs. Exact Windows workflows and raw process logs are included. The respective workflow commits contain the runnable Windows inputs. Compare variants within a cohort and platform.

- [Startup phases Windows run](https://github.com/Siuuuers/dwm/actions/runs/47452943302)
- [Deferred Windows run](https://github.com/Siuuuers/dwm/actions/runs/47453136610)
- [Settings Windows run](https://github.com/Siuuuers/dwm/actions/runs/47453224260)
- [Backup-Only-Save Windows run](https://github.com/Siuuuers/dwm/actions/runs/47453591291)
- [Backup-Only-Settings Windows run](https://github.com/Siuuuers/dwm/actions/runs/47453537013)
