# Opening reading history from a real title session

The baseline is Siuuuers/dwm commit 86604a57. All runs used the same cloud Linux machine (AMD EPYC 7763), Godot 4.6.3 stable, Mesa llvmpipe compatibility renderer, X11 virtual display at 1280 × 800, and dummy audio. Each sample launched a fresh game process with an isolated user directory. Alternating baseline and experimental order across pairs reduces ordering bias. System file caches were allowed to stay warm.

The input script clicks New Account on Day 1 or logs in and loads manual slot 1 on Day 7. It waits for the current caption to finish revealing and clicks History. Dispatch measures synchronous input handling. Open measures the same click through the first post-draw signal with History open. The screenshot readback, scroll, Close action and save-byte checks happen after that interval. This measures a first open in a running session. It excludes boot, save loading and subsequent opens.

The Day 1 route has one caption. The Day 7 save opens on line.Day7.untouched.impulse.004 and projects 47 captions, including earlier passages. English shows 47 labels. Japanese with English secondary shows 94. The probe checks initial scroll position and focus on the scroll control, reads ordered label names, language tags and parsed text, then scrolls to the bottom. It hashes the same 850 × 430 region at the top and bottom. It closes History, verifies the same narrative line and waits for normal game shutdown. The shared-theme and bilingual row-mounting series also check the loaded manual slot byte-for-byte after shutdown. Screen-reader speech output, native Windows presentation, every save slot and other story routes are outside these measurements.

Two independent experiments apply to the original baseline. The row-mounting experiment builds the rows outside the scene tree and batches the theme overrides on each label. The shared-theme experiment keeps the original mounting order and builds one caption theme per language for each open. Both keep individual caption labels, separators, focus handlers and localized text.

## Results

Median click-to-first-frame time in milliseconds. A pair favors the experiment when its elapsed time is lower than the baseline for that same pair.

| Experiment | Route | Baseline | Experiment | Pairs faster |
|---|---|---:|---:|---:|
| row mounting | Day 1, en | 54.4 | 47.2 | 2/4 |
| row mounting | Day 7, en | 128.1 | 112.0 | 2/4 |
| row mounting | Day 7, ja+en | 193.2 | 206.8 | 3/8 |
| shared theme | Day 7, en | 116.9 | 131.5 | 2/5 |
| shared theme | Day 7, ja+en | 207.6 | 210.0 | 3/5 |

A separate instrumented baseline Day 7 English run spent 29.6 ms projecting the history, including 19.4 ms preparing the Day6.A programme, 21.7 ms acquiring the pause, and 58.4 ms presenting the overlay. Localization took 0.18 ms. These phase timings are diagnostic observations from one process.

Batching reduced the median English click-to-frame time on both days, with two wins in four pairs on each route. The Day 7 bilingual median rose by 7 percent. Shared themes also raised the median on both Day 7 workloads. Neither experiment was selected for a production change.

## Reproduction

Use an imported disposable checkout of 86604a57 with the native game dependencies. Set HISTORY_GAME to its absolute path, GODOT_BIN to the Godot 4.6.3 executable and XVFB_BIN to Xvfb. The Day 7 test profile is available at tests/manual/issuer-title-profile in commit 8aafa21. Set HISTORY_FIXTURE to the absolute path of that fixture. The runner copies it for each sample. Python 3, Bash and coreutils are required. Invoke from the evidence directory.

```sh
bash run.sh 1 base-1-1.log
bash run.sh 7 base-7-1.log
HISTORY_LANGUAGE=dual bash run.sh 7 base-dual-1.log
```

Apply one experimental patch at a time to the clean disposable checkout with git apply. Use the same game, engine and fixture for each side of the comparison. For the four row-mounting pairs, name logs base-{1,7}-N.log and batch-{1,7}-N.log. For the five shared-theme pairs, use base-{en,dual}-N.log and theme-{en,dual}-N.log. Alternate the first variant each pair. Run collect.py with the log directory and output CSV path to verify the comparison and print medians. Use eight bilingual pairs for the row-mounting experiment. The English row-mounting series predates the slot-byte check. The bilingual row-mounting series uses base-bilingual-N.log and batch-bilingual-N.log and includes the slot-byte check.

## Regression checks

All 52 rendered sessions completed successfully. Ordered label identities, locale tags, parsed text, scroll range and sampled pixels matched within each workload. The 36 runs with a manual-slot hash check preserved the original save bytes. Every run checked the initial focus and closed onto the original line.

The reading-rail GUT suite passed 11 tests and 188 assertions on each version. Six of those tests target History directly (122 assertions). Some runs on the baseline and both experiments emitted a witnessed-caption resource load error during shutdown, after GUT reported its results. All three also reported a shutdown object leak in the full-suite run. The rendered player probes did not emit those errors. The timing study does not establish an all-platform regression pass.
