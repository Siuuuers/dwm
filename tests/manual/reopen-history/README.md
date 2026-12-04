# Opening the same History twice

Draft PR #706 compares e2027170c922cb095083b3befff050242b840fa0 to 86604a57b7b52f82a42046539766ea36ff4fe3f6. It is independent of the History projection changes in PR #705. The original History panel leaves its rows mounted on Close, then removes and rebuilds them when the reader returns. The draft stores the normalized rows used for the last successful presentation. On a matching presentation it reuses the mounted controls. A change in primary or secondary text, language, text scale, font style, text color or separator color rebuilds the rows. Admission, opening scroll position, keyboard focus, and assistive-action generation are checked or refreshed on every opening.

## Timings

Each of five independent pairs per workload ran both revisions in alternating order on the same machine with Godot 4.6.3. Each fresh process opened History four times at one accepted line. First-open latency is reported independently. The repeat figure is the median of the three reopens in each process, then the median across the five processes. The interval runs from actual input to the first post-draw signal with the overlay open. After timing each open, the probe hashes the top image region, scrolls to the bottom, hashes the lower region, closes and confirms it returned to the original line. The scroll and image checks are outside the timed interval. The repeat path waits for input admission and allows four process frames before its next click.

Day 1 starts a new account and displays one caption. Day 7 restores an isolated copy of manual slot 1 at line.Day7.untouched.impulse.004. The English version displays 47 labels. Japanese with English subtitles displays 94. Linux uses the Xvfb display and Mesa llvmpipe. Windows pairs load the two actual release packs with the same official Windows engine. The runner verifies both archive and file hashes before measuring. Timing uses the game’s drawn frame and excludes physical panel delivery and screen reader speech latency.

## Reproduction

For Linux, use an imported baseline or draft checkout with the native dependencies. Set HISTORY_GAME to its absolute path and GODOT_BIN and XVFB_BIN to the executables. HISTORY_FIXTURE points to tests/manual/issuer-title-profile in commit 8aafa21. From the directory containing run.sh and history.gd, invoke bash run.sh 1 or bash run.sh 7 with an absolute log path. Set HISTORY_LANGUAGE=dual for Japanese plus English. Alternate the builds for five pairs. Run report.py with the log folder to verify output parity and write samples.csv.

The Windows comparison and accessibility scripts are on measure/windows-reopen-history. The Windows result files are extracted from the ordered console output of the measured job, which also verified manual-slot bytes.

## Results

Baseline 86604a57 and draft e202717 used the same Godot 4.6.3 binary within each platform. Final head 366cd218 adds one frame wait in the regression test to release queued controls. Game code is identical to the measured build.

### Linux

| Route | Open | Baseline | Draft | Speedup | Faster pairs |
|---|---|---:|---:|---:|---:|
| Day 1 English | first | 49.39 ms | 59.52 ms | 0.83× | 1/5 |
| Day 1 English | repeat | 41.60 ms | 35.32 ms | 1.18× | 4/5 |
| Day 7 English | first | 236.91 ms | 232.00 ms | 1.02× | 2/5 |
| Day 7 English | repeat | 94.77 ms | 49.68 ms | 1.91× | 5/5 |
| Day 7 bilingual | first | 284.61 ms | 266.38 ms | 1.07× | 3/5 |
| Day 7 bilingual | repeat | 193.54 ms | 55.69 ms | 3.48× | 5/5 |

### Windows

| Route | Open | Baseline | Draft | Speedup | Faster pairs |
|---|---|---:|---:|---:|---:|
| Day 1 English | first | 39.60 ms | 41.66 ms | 0.95× | 0/5 |
| Day 1 English | repeat | 29.35 ms | 28.39 ms | 1.03× | 4/5 |
| Day 7 English | first | 155.27 ms | 111.03 ms | 1.40× | 3/5 |
| Day 7 English | repeat | 79.68 ms | 37.20 ms | 2.14× | 5/5 |
| Day 7 bilingual | first | 204.12 ms | 204.24 ms | 1.00× | 2/5 |
| Day 7 bilingual | repeat | 127.30 ms | 45.62 ms | 2.79× | 5/5 |

### Behavior checks

The 17 focused tests passed 5,294 assertions. GUT also reported orphan nodes in two existing tests. The new regression test passed independently with 22 assertions. All 868 ordered action identities matched the original seven-day trace, with 3,456 assertions passing. Advancing from the first Day 1 line to the second and reopening showed two captions on both revisions, with matching text, scroll and pixel hashes. Each timed Day 7 session preserved the original manual-slot bytes.

The combined game code from drafts #705 and #706 also passed 21 focused tests (5,310 assertions) and the seven-day replay (868 matching ordered actions and 3,456 assertions). The speedups in these tables apply to #706 alone.

Windows UI Automation exposed the same six caption texts at the bottom of the English Day 7 scroll view on both builds. The single enabled, visible Close action was invoked through UI Automation on all eight opens. The game returned to the original line and the manual save remained byte-identical. Screen-reader speech and physical display latency were unmeasured.

GitHub reported 73 successful checks and 11 skipped checks on draft head 366cd218.

The timing results describe clicking History at the measured story positions. Startup, advancing dialogue, newly changed rows, assistive speech latency and other runtime systems have separate costs. Cold opens still build every row. Linux Day 1 first-open latency increased in four of five pairs.

[Draft PR](https://github.com/Siuuuers/dwm/pull/706) · [Windows release validation](https://github.com/Siuuuers/dwm/actions/runs/47304732424) · [Paired Windows run](https://github.com/Siuuuers/dwm/actions/runs/47305323956)
