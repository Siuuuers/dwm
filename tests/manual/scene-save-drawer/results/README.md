# Opening the in-game Save drawer

This experiment compares original commit `86604a57b7b52f82a42046539766ea36ff4fe3f6` with `8c159e38cfb258ca24f11a6dfae6d7ab9f88dc85`. Both use Godot 4.6.3. The candidate computes scene-wide save and load permissions once per slot-list refresh and rechecks them when the player prepares an action.

## Click to first rendered drawer

Each row covers six paired fresh game processes per build. The order alternates by pair. Each player opens Save four times from the caption rail and uses Back to return to the same line. First-open numbers are medians across six processes. Reopen numbers use the median of three reopenings per process, then the median across the six processes. All durations are milliseconds. Pairs faster counts pairs where the candidate took less time. The Linux Day 1 confirmation reversed the initial execution order.

| Platform and series | Save slots | Opening | Original | Candidate | Pairs faster |
|---|---|---|---:|---:|---:|
| Linux initial | Day 1, empty | first | 55.17 | 74.27 | 0/6 |
| Linux initial | Day 1, empty | repeat | 51.09 | 42.76 | 5/6 |
| Linux initial | Day 7, one occupied | first | 54.28 | 56.06 | 2/6 |
| Linux initial | Day 7, one occupied | repeat | 45.69 | 50.02 | 2/6 |
| Linux inventory | Day 7, one occupied | first | 71.38 | 59.92 | 5/6 |
| Linux inventory | Day 7, one occupied | repeat | 52.39 | 48.37 | 5/6 |
| Linux inventory | Day 7, seven occupied | first | 107.34 | 102.11 | 4/6 |
| Linux inventory | Day 7, seven occupied | repeat | 79.17 | 71.91 | 4/6 |
| Linux confirmation | Day 1, empty | first | 66.56 | 59.00 | 4/6 |
| Linux confirmation | Day 1, empty | repeat | 49.72 | 43.27 | 4/6 |
| Windows release pack | Day 1, empty | first | 55.41 | 48.12 | 5/6 |
| Windows release pack | Day 1, empty | repeat | 40.59 | 37.89 | 5/6 |
| Windows release pack | Day 7, one occupied | first | 52.06 | 48.38 | 5/6 |
| Windows release pack | Day 7, one occupied | repeat | 40.93 | 37.92 | 6/6 |
| Windows release pack | Day 7, seven occupied | first | 79.35 | 77.07 | 4/6 |
| Windows release pack | Day 7, seven occupied | repeat | 67.24 | 63.87 | 6/6 |

## Isolated slot-list time

After the fourth rendered open, each game made twelve additional projections and verified that all records matched. Each row summarizes the six process medians per build.

| Platform | Save slots | Original ms | Candidate ms | Speedup | Pairs faster |
|---|---|---:|---:|---:|---:|
| Linux inventory | Day 7, one occupied | 5.73 | 2.10 | 2.73× | 6/6 |
| Linux inventory | Day 7, seven occupied | 31.30 | 27.14 | 1.15× | 5/6 |
| Windows release pack | Day 1, empty | 4.48 | 2.21 | 2.02× | 6/6 |
| Windows release pack | Day 7, one occupied | 5.13 | 2.59 | 1.98× | 6/6 |
| Windows release pack | Day 7, seven occupied | 32.17 | 27.96 | 1.15× | 6/6 |

## Reproduction and scope

Use the same host and engine per comparison. On Linux set HISTORY_GAME to an imported checkout, HISTORY_FIXTURE to the issuer-title-profile directory in the measurement branch, GODOT_BIN to the Godot executable and XVFB_BIN to Xvfb. For the full profile, copy the six files in fixture into a temporary copy of issuer-title-profile/saves. Run the appropriate run.sh with the day number and absolute output log path. The Windows measurement workflow in this branch verifies official build receipts and runs both exported packs with the same Godot console executable. All time samples and checksums are included.

Run report.py against each sample directory with its route keys. It checks slot actions, accessibility labels, panel pixel hash, focus, story line and saved-file integrity on each build. Run lookup.py against linux/full with keys single full or windows with keys 1 7 full. For the baseline instrumentation, the twelve Day 1 drawer opens made eight save-permission checks each, taking a median 2.63 ms of 4.24 ms to project the list. The twelve Day 7 opens made eight save checks and one load check, taking medians of 2.70 and 0.20 ms within a 4.91 ms projection.

The timing interval begins at a real pointer click after the story line has finished revealing. It includes input dispatch and the first rendered drawer frame. It excludes story reveal, login, saving to disk and loading a checkpoint. Linux used software rendering and Windows used a hosted runner. These measurements do not establish physical-display latency, human screen-reader experience, other story routes, or a game-wide speedup.

## Regression checks

The candidate passed 33 focused tests and 1,311 assertions. The original ran 32 tests and 1,247 assertions. Both reported the same ObjectDB shutdown warning. A preliminary run without waiting for bootstrap also reported a style preload error at shutdown. The initialized runs above completed without that error. The full-week candidate replay matched all 868 baseline action identities in order and passed 3,456 assertions. A separate rendered session saved six empty slots, then a fresh process loaded the newly written seventh slot and returned to the same Day 7 line. Opening and closing the drawer preserved every tested manual slot byte.

All sixteen native Windows accessibility opens exposed the expected nine slot names. The test invoked Back through Windows UI Automation and verified that the game resumed in English and Japanese with English secondary text. Original and candidate pixels matched within each platform, series and route for the sampled region. The full Windows workflow is at https://github.com/Siuuuers/dwm/actions/runs/47315490827.

Windows first opens improved by 2.3–7.3 ms across the three inventories. Linux first opens had mixed outcomes across independent runs. These results support a targeted draft for review and give no game-wide speedup estimate.

Draft PR #708 finished with 72 successful checks and 11 skipped. Its first Windows reading_delivery run measured a foreground delay of 187 ms against a 200 ms minimum. The same revision passed on rerun. Four matching native-pause tests also passed in three independent Linux runs per revision, with 94 assertions per run. Intentional timing and test thresholds are the same in both builds.

The follow-up directory records a separate seven-slot cache experiment and its measured memory cost.
