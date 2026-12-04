# Day 1 New Account startup

These cloud measurements use Godot 4.6.3 standard and baseline 86604a57. The experiment adds the default Dialogic layout scene as the first optional background resource after runtime readiness. Godot's existing loader owns the request. The background queue continues with its usual resources. This experiment is separate from the parser and allocation changes in PRs #739 and #740.

## What the measurements cover

All runs start in a new private data directory and click the real title button. A fresh profile enters the new run directly. The button handler asks for replacement confirmation only if a live run or autosave would be replaced. We corrected the earlier benchmark description after explicitly counting confirmation clicks. Every sample checks the English opening caption ID and text hash, History label and availability, and zero confirmation clicks.

Each cohort uses six processes per variant on one host. Windows cohorts use separate windows-2022 Actions jobs. Linux runs use Xvfb with llvmpipe. Compare variants within a cohort and host. The three diagnostic cohorts insert timestamps in memory and print them after the measurement. The overview includes unchanged baseline control launches. The second cohort adds native activation, layout and publication timings. The third breaks those down into base lookup, layer construction and texture loads. Nested intervals overlap. Disk caches are left in host-managed state.

The two candidate comparisons use uninstrumented game code and alternate baseline with candidate. The filenames use base and trace to match the other cohorts. Here trace identifies the one-line background queue change. The ready cohort clicks after runtime readiness and a drawn title frame. The early cohort clicks on the first drawn enabled title while runtime initialization is still pending. The endpoint is the first engine post-draw after the reading-history control is admitted at the opening caption. Input latency excludes player deliberation. Engine uptime also captures changes in work performed before the button press. Art-region pixel hashes must agree within each cohort and host.

summary.csv gives the minimum, median and maximum in milliseconds. trials.csv has the individual results. The Linux Day 7 fixture at revision 95bb4f87 under tests/manual/issuer-title-profile exercises an existing manual save in English and Japanese/English. Restore checks include the caption, four Save drawer presentations, accessible labels, focus, pixels and original slot bytes. System speech and physical input-to-display latency are outside this measurement.

For reproduction, point HISTORY_GAME to a disposable Godot-imported checkout, and set GODOT_BIN, XVFB_BIN and HISTORY_FIXTURE. The overview, detail, assets, prefetch and early directories each use verify.sh (run with Bash); the overview files are at the top level. checks and restore are run via check-tests.sh and check-save.sh. Each Windows directory records the workflow, source commit, runner and successful run URL. Use report.py and restore/check.py to validate the collected outputs.

## Results

The deepest diagnostic cohort placed 70.68 ms on Windows and 103.69 ms on Linux in the first default base-layout information lookup. The next scene instantiation took 0.31 and 0.17 ms. This is wall time inside resource lookup and includes any Godot loader contention. Artwork publication took 12.63 ms and 72.62 ms, respectively. The two first-picture loads account for most of that interval.

| Input to first drawn caption | Windows baseline | Windows candidate | Linux baseline | Linux candidate |
| --- | ---: | ---: | ---: | ---: |
| Click after runtime is ready | 282.71 ms | 275.46 ms | 431.96 ms | 361.43 ms |
| Click on first available title frame | 1,943.90 ms | 1,865.09 ms | 2,811.41 ms | 2,707.92 ms |

All four comparisons have overlapping individual ranges. The elapsed time since engine initialization at the drawn opening also had a lower median in all four comparisons. Timing for entering the desktop and other optional destinations after reordering their background loads remains unmeasured here.

Both focused suites passed (23 tests, 249 assertions). All 96 opening launches matched the expected caption and History outcome, the 48 candidate comparison runs matched art-region pixels within host and cohort, and the Day 7 save checks passed.
