# Snapshot construction during keyboard quick saves

This study compares the game-wide baseline 86604a57 with the existing candidate in PR #673 (candidate.sha). Its primitive validator checks the same JSON-compatible value types and constructs a diagnostic path when a value fails validation.

## Timing and behavior

The cloud Linux workload uses Godot 4.6.3, the compatibility renderer, a 1280×800 Xvfb display, Mesa software rendering and dummy audio. Each launch starts with a disposable profile. It starts a fresh story on Day 1 or loads a fixed manual slot on Day 7. At a fully revealed line, it clicks Save, sends F5 down and up, and waits for a drawn frame with an accessible Saved notice. It checks the pause handle, selected drawer entry, accessible status, focus, quick-save document, and resumed line. Each launch performs four saves. Day 7 runs also hash the manual slot files before and after the launch.

The player timings use three launches per day per revision in baseline, trial, trial, baseline, baseline, trial order. Each launch runs on both days in sequence. The report gives all three launch medians, the median across those three, and the count of faster paired launches. Each timing pair matches the same day and launch number. Player timings use source revisions without added timers.

A separate instrumented launch on each revision and day records four saves. It times normalization and the full snapshot build during quick-save preparation. Within the build it times input validation, board and reading projections, and output validation. Within the input and output validation phases it measures the primitive check. Parent timings include nested timings. The phase data and end-to-end timings come from separate launches, so they cannot establish how much of a frame-latency change was caused by a given phase.

The four corresponding Day 7 documents use the same initial run identity. The report compares their entire parsed contents apart from saved_time. Fresh Day 1 runs have independently allocated run identities. The primitive probe compares complete success and error records, including exact messages, paths, and which error appears first. It covers valid values, non-finite numbers, engine-specific value types, non-string keys, arrays, nested dictionaries, four root path formats and depths from zero through eight.

## Reproduction

Run python3 report.py to validate the archived records and reproduce summary.txt. The action and detail directories contain the Godot probes, runner scripts, logs and parsed Day 7 receipts. To perform new action runs, set HISTORY_GAME to a disposable imported checkout, Xvfb and Godot binary paths in XVFB_BIN and GODOT_BIN, and HISTORY_FIXTURE to the fixed Day 7 profile. Run trials.sh in Bash. Each trace SHA identifies an instrumented child of the corresponding source revision. The patches and generator are included. details.sh runs the instrumented probes, malformed-input comparisons, and focused Godot tests in that checkout. Windows frame timings and native speech output are outside this experiment.

## Results

On Day 7, median input dispatch fell from 41.76 to 33.49 ms, with all three paired launches faster. Median time to the drawn Saved notice fell from 79.20 to 67.01 ms, with two of three pairs faster. On Day 1 the median time to Saved rose from 61.78 to 62.97 ms, with one of three pairs faster. The instrumented check of the output snapshot's primitive values fell from 269 to 180 µs on Day 1 and 341 to 213 µs on Day 7. Validating the full output snapshot still took about 2.4–2.5 ms on the trial. The game-wide 100× target remains open.

The candidate passed 49 existing tests (1,175 assertions) across save document schema, production pause control and scene pause quick load. All 328 differential primitive validation cases matched. The four Day 7 parsed quick saves matched apart from their save times. No merge or production deployment was performed.
