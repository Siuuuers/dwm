# Reading session construction in completed save validation

This is an incremental cloud experiment on top of 2a2141fc (PR #673). The project-wide baseline is 86604a57. The trial replaces three same-script resource lookups in SoloReadingSession with direct construction of the same GDScript class. Each call still creates a fresh session. Session configuration, checkpoint projection, expansion, normalization, and save validation use their existing implementations.

## Live saves

The Linux runner uses Godot 4.6.3, Xvfb at 1280×800, Mesa software rendering, and dummy audio. It starts a new Day 1 game or loads the fixed Day 7 profile, clicks Save from a fully revealed caption, then sends F5 down and up in the drawer. Dispatch ends after the input call. Draw ends on the first observed drawn frame with a visible Saved notice. The runner checks pause custody, the selected entry, focus, the accessible status name and the quick-save document. It then closes the drawer and checks the resumed line and restored Save focus. Day 7 manual slot files are hashed before and after each launch.

Each uninstrumented launch contains four saves. Three paired launches per day run in baseline, trial, trial, baseline, baseline, trial order, with Day 1 followed by Day 7 for each revision. summary.txt reports the median for each launch and the median across the three. The end-to-end samples contain no extra timers inside the game. Separate instrumented launches (four saves per day and revision) divide output snapshot validation into individual checks. Whole-build and output timings include their nested checks. These shorter attribution runs have independent scheduling variability.

## Checkpoint behavior

The differential probe uses the same saved Day 7 checkpoint on both revisions. It checks compact and expanded forms, missing fields, unknown identifiers, and malformed publication metadata through the three affected helpers. It compares success flags and SHA-256 digests of the complete returned data and diagnostics after removing the process-local session object. A separate repeated-call timing measures valid checkpoint helpers. The full comparison of the persisted Day 7 saves excludes only their wall-clock save times. The measured Day 1 sessions each have fresh game identities.

## Reproduction

Run python3 report.py to validate the records and regenerate summary.txt. To rerun live workloads, set HISTORY_GAME to an imported disposable checkout, HISTORY_FIXTURE to the Day 7 fixture, and GODOT_BIN and XVFB_BIN to the corresponding binary paths. Run trials.sh and checks.sh in Bash. run.sh plus save.gd at this directory's root are the instrumented Day 1/7 probe. It also requires DWM_RECEIPT, a temporary absolute prefix for the parsed save receipts. candidate.patch contains only the change under evaluation. instrument.patch adds timers to the PR #673 parent. trace.sha and trialtrace.sha identify the baseline and trial instrumented commits. These Linux measurements cover the tested F5 path and exclude packaged Windows timings and assistive-technology speech latency.

## Outcome

With PR #673 as parent, the baseline's consistency check against game state took 1.21 ms on Day 1 and 1.07 ms on Day 7. Checking the reading position separately took 0.79 and 0.71 ms. These were the two largest timed checks in completed snapshot validation. Directly constructing the reading session gave mixed results. On Day 1 the median time from F5 to visible Saved fell from 67.70 to 63.94 ms, with three of three paired launches faster. On Day 7 it rose from 73.10 to 81.67 ms, with one of three faster. The repeated-call checkpoint microbenchmarks also gave mixed results between launches.

The trial passed the save document schema, scene compiler cache, scene day reading, and pause quick-load suites (42 tests, 1,056 assertions). All 78 differential checkpoint results matched in each launch. All four corresponding Day 7 save documents matched after excluding save time. This candidate is retained on the measurement branch.
