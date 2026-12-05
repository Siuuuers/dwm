# First-use Dialogic event caching on the new account route

The baseline 86604a57 constructs Dialogic's ordered event prototypes when its runtime handler becomes ready. The experimental handler invalidates the previous array and allows the existing get_event_cache accessor to populate it on demand. This changes one line. No game timer, caption policy, animation, file format or player input was changed.

Within each cloud host (Godot 4.6.3), each of six app visit orders ran twice for both versions, reversing version order per pair. Three orders clicked New Account as soon as the title was usable. The other three waited for runtime readiness and a drawn frame before clicking. This gives six matched pairs per policy per host. Linux ran an imported project with software rendering. Windows loaded two Windows release packs on the same runner. Each process used fresh app data and continued through Contacts, Shop and Minesweeper. Each input-to-caption observation includes normal engine scheduling, authored presentation and game work.

| Host | Click policy | Interval | Baseline median (ms) | First-use median (ms) | Median paired change (ms) | First-use shorter |
|---|---|---|---:|---:|---:|---:|
| linux | early | Usable title to click | 0.10 | 0.09 | -0.00 | 4/6 |
| linux | early | Click to first caption | 2611.86 | 2779.46 | +255.79 | 0/6 |
| linux | early | Engine start to caption | 5150.11 | 5207.23 | +31.17 | 2/6 |
| linux | early | Longest sampled interval after click | 305.82 | 449.69 | +139.94 | 0/6 |
| linux | ready | Usable title to click | 2374.69 | 2334.31 | +9.51 | 3/6 |
| linux | ready | Click to first caption | 399.95 | 519.03 | +125.58 | 0/6 |
| linux | ready | Engine start to caption | 5410.11 | 5555.13 | +15.76 | 3/6 |
| linux | ready | Longest sampled interval after click | 367.75 | 483.35 | +118.18 | 0/6 |
| windows | early | Usable title to click | 4.06 | 3.91 | -0.12 | 5/6 |
| windows | early | Click to first caption | 2103.31 | 2144.14 | +47.76 | 0/6 |
| windows | early | Engine start to caption | 4478.39 | 4563.29 | +21.80 | 2/6 |
| windows | early | Longest sampled interval after click | 255.38 | 353.10 | +97.91 | 0/6 |
| windows | ready | Usable title to click | 1939.52 | 1867.78 | -55.43 | 6/6 |
| windows | ready | Click to first caption | 292.15 | 387.67 | +93.99 | 0/6 |
| windows | ready | Engine start to caption | 4637.54 | 4617.43 | -8.40 | 4/6 |
| windows | ready | Longest sampled interval after click | 258.11 | 352.21 | +90.81 | 0/6 |

The ready policy deliberately waits. Its title-to-click time measures time spent waiting for the runtime as observed by the driver. The early policy follows the first enabled button. Engine uptime excludes OS process creation. Interval sampling starts just before input and ends at the drawn caption, so the last partial process-frame interval is excluded. Individual spans include concurrent resource work. The idle and early cohorts used different app orders, and timings compare versions only within each policy.

After the first drawn caption the harness reads the existing cache directly to verify ordering. It does not ask the accessor to populate it. On each host the event prototype paths were identical in every process. All 48 routes matched launcher and app controls, semantic focus and the final dialogue state. A separate Linux route for each version processed every authored Day 1–7 timeline. It compared event script order, serialized event text, indentation-related metadata, reconstructed timeline text and source-line indices. These checks cover parsing and the exercised opening, not a full played week or a save migration.

Four further diagnostic Linux processes recorded startup-handler and event-cache timestamps in memory. These traces confirm where the work moved and do not contribute to the primary performance figures. See trace.csv for timings relative to input. Detailed samples and block-level timing are in cache-samples.csv, cache-summary.csv and the raw logs.

From this folder run `python3 analyze.py`, `python3 cache-timing.py`, `python3 verify-checks.py` and `python3 verify-windows.py` to regenerate or check the evidence. Linux reproduction requires an imported disposable baseline checkout, HISTORY_GAME, GODOT_BIN and XVFB_BIN. Run linux/routes.sh first, then week/measure.sh and trace/measure.sh. Windows receipts identify the source, runner logs and package hashes. The producer is in windows/run.ps1.

On Linux the eager cache was complete by the time the Dialogic handler returned. The first-use cache was empty at handler return and started 94–97 ms later in the two diagnostic processes. A separate six-process Linux baseline trace timed the 22 ordinary event script requests inside the cache loop. Across processes the sum of loader calls took a median 61.37 ms, existence checks 0.98 ms and constructing instances 0.60 ms. The two sentinel events are outside that loop. The Audio, Call and Settings scripts had the largest individual median request times (12.65, 9.44 and 8.66 ms). This includes dependent resource work. Recheck these samples with `python3 resources/analyze.py`.
Keep eager Dialogic event-cache construction. First-use loading lengthened New Account click to first caption in all 24 matched pairs across both hosts and click policies. After runtime readiness, medians rose from 292 to 388 ms in the Windows release and 400 to 519 ms on Linux. The longest sampled frame interval after input also grew in all 24 pairs. The experiment stays off the production branch.
