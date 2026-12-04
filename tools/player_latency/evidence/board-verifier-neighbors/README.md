# Verifying Minesweeper candidates

Draft 713 reuses the ordered neighbor list from MinesweeperBoardSchema within one candidate layout. Newly revealed cells are evaluated once even when they have no existing clue record. An already revealed cell needs another calculation only while it has hidden neighbors. Once its clue is complete, later deductions cannot make a cell hidden again. Each verifier invocation owns its neighborhood table. The table grows with the number of cells touched and is discarded after that invocation. Peak memory was not measured.

The main series uses the repository's BenchmarkMinesweeperGenerator.run_search_case with the catalog dimensions, default benchmark capabilities and seed ordinals 0, 1 and 2. Each call derives deterministic nonces, creates the search kernel and advances it to certification. This benchmark explicitly selects candidate search even for the default capability group. The ordinary public first-reveal method takes a different path. The public series below times that path separately.

Each Linux and Windows comparison has four fresh Godot 4.6.3 headless processes per build on a single host. The revisions were interleaved across twelve processes. Tables show the median per-process sum for all three seeds within a difficulty. The comparison is original baseline 86604a57b7b52f82a42046539766ea36ff4fe3f6, draft 670 at 0ada5760805b40422d588011ef0bb9274b788ead, and new runtime code cff4b83b14cc95ac79e9867f9dae03b2259576a8. PR 713 head 47be569a5105287d896e12881b38625bb57a6022 adds a test assertion only. Every timed search returned the same case ID, forced cell, capabilities, search operation count and slice count on all builds and both platforms.

The public Linux series measures materialize_first_reveal at the center of each catalog size using ordinary capabilities, plus begin_debug followed by run_debug_slice to certification with forced_no_guess. It uses one deterministic spec per difficulty and mode with zero extra mines. Timers exclude test setup, frame waits and result hashing. Each build must match the entire returned value and slice count for each public case. These measurements describe generation work inside the public methods. Input handling, display, and time intentionally spent waiting between slices are outside the timer.

Separate trace runs accumulate the verifier's work by stage. The rule timers for adjacent, subset and global deductions are nested inside the rules total. On Expert seed 2, the replay of 3,780 deduction or dead-end checks took 211–214 ms for constraint refresh on PR 670 and 123–136 ms on PR 713 in the two Linux traces per build. Ordering the active constraints still took 78 ms on the new draft. Counting mines around a revealed cell took 27–28 ms in aggregate on PR 670 and 31–35 ms on PR 713 in the same traces. Timing instrumentation and cache allocation can affect these breakdowns. The headline results exclude all tracing.

The exhaustive check hashes the complete verifier result for every one of the 512 three-by-three mine layouts, all nine starting cells, and budgets 0, 2 and 9, in a fixed order. All 13,824 responses produce the same digest on the original baseline and the new code. All seven registered verifier fixtures also have matching result digests, including negative cases and the four-rule proof. The same check compares the entire certified generator frontier for ordinal 0 at all three difficulties and all four capability groups. This includes mine layout, dispositions, RNG state, preparation status and logical counters. The rendered first-reveal integration checks create and load real save slots in both directions between the original and new revisions.

The probe, run scripts, raw logs and tables are included. To reproduce, copy probe.gd to tests/manual/board_solver_probe.gd in an imported checkout with the matching native extensions. The scripts record the paths in the cloud checkout and should be adapted before running elsewhere. Run final/run.sh with the trial labels in the order recorded in windows.yml. Repeat with public/probe.gd and public/run.sh for the public Linux series. Use report.py with the final, windows and public result directories to regenerate the CSVs. The checks directory contains the exhaustive driver and a copy of the repository search driver returning the complete frontier for comparison. The restore directory contains the bidirectional save procedure. The timings are limited to the stated corpus and hardware.

[Draft 713](https://github.com/Siuuuers/dwm/pull/713) · [Windows benchmark](https://github.com/Siuuuers/dwm/actions/runs/47332418067)

Two development comparisons isolate the changes. In cache-only, parent is draft 670 and draft is b684c3c, the first implementation commit in draft 713. Expert three-seed medians were 857.7 and 800.8 ms respectively. In ablation, parent is draft 670 plus only the one-line skip-only.patch and draft is the complete new runtime. That paired series measured 947.7 and 754.8 ms. Compare within each series only. Differences between runs on the cloud host are visible in the raw timings.

## Three-seed certified search

| Host | Difficulty | Original | Draft 670 | Draft 713 | Original / 713 |
|---|---|---:|---:|---:|---:|
| Linux | beginner | 54.0 ms | 15.1 ms | 10.3 ms | 5.24× |
| Linux | intermediate | 1,088.1 ms | 92.3 ms | 68.9 ms | 15.79× |
| Linux | expert | 12,680.2 ms | 952.4 ms | 799.7 ms | 15.86× |
| Windows | beginner | 34.2 ms | 9.4 ms | 8.1 ms | 4.22× |
| Windows | intermediate | 725.5 ms | 58.1 ms | 49.1 ms | 14.79× |
| Windows | expert | 8,644.0 ms | 610.1 ms | 521.4 ms | 16.58× |

## Public generator methods on Linux

| Difficulty | First-reveal path | Original | Draft 670 | Draft 713 |
|---|---|---:|---:|---:|
| beginner | ordinary | 0.450 ms | 0.335 ms | 0.385 ms |
| beginner | debug | 14.081 ms | 4.313 ms | 3.924 ms |
| intermediate | ordinary | 0.729 ms | 0.665 ms | 0.653 ms |
| intermediate | debug | 193.120 ms | 17.487 ms | 16.748 ms |
| expert | ordinary | 1.629 ms | 1.600 ms | 1.470 ms |
| expert | debug | 1,288.220 ms | 107.511 ms | 94.061 ms |

The original and new revisions wrote byte-identical Expert debug preparation after one public search slice. Each revision resumed the other’s serialized preparation in a fresh process. Both reached the same complete certified result and total of 19 slices as the uninterrupted public benchmark. Separate rendered tests exercised actual save-slot creation and restoration in both directions. The focused solver suites passed 63 tests and 517 assertions. The rendered cross-version saves passed 334 assertions.
