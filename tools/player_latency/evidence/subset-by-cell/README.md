# Selecting Minesweeper subset deductions

Draft PR 715 builds on PR 714. The original revision is 86604a57, the parent is 599a5568, and the candidate is aefa5359. PR head 8eb6d2c3 removes two comments. Each superset contains the first hidden cell of the smaller clue. Building a list per hidden cell in canonical order therefore narrows the inner loop while preserving the first applicable proof. The returned difference inherits ascending cell order from the larger clue.

## Running the comparisons

Use Godot 4.6.3 standard. Import each revision, copy the desired probe into tests/manual, then run the executable with the project as the working directory and arguments `--headless --script res://tests/manual/search.gd` (substitute the probe filename). For verification.gd, also place board_frontier_driver.gd in tests/manual. Run report.py alongside the raw logs to reproduce medians.csv.

Search times cover deterministic candidate generation and verification for three seed ordinals, summed within each fresh process before taking the median. The Linux parent and candidate alternate, followed by four separate original-game reference runs on the same host. The Windows workflow interleaves all three revisions on one Windows 2022 cloud runner. The selected-cell Linux probe records complete center and bottom-right certified starts and individual slice durations. The longest-slice value is the median across processes of each process's longest slice. Generator measurements cover an ordinary center first reveal and the public Debug Pack preparation. Each probe checks full output digests or logical counters. Engine startup, event delivery, drawing and scheduled waits fall outside the timed intervals.

The proof comparison hashes each entire verifier response, including trace and error details, in the same order across revisions. It includes 13,824 budgeted 3×3 cases, 1,484 rectangular cases, 4,112 sampled 4×4 cases, seven fixtures and twelve generator frontiers. Resume tests exchange an actual partially prepared Expert board in both directions between the original and the candidate. The integration logs cover actual first-reveal save-slot creation and loading.

An independent instrumented run counts visits to the inner subset loop. Across the three Expert searches the previous draft visited 86,972 pairs and this draft visited 11,150. These diagnostic runs are excluded from timing. count.py instruments the verifier in a disposable checkout and pair-probe.gd reads the counter. The matched Windows benchmark is Actions run 47335727643.
