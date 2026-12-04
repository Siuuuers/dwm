# Maintaining Minesweeper clue order

Draft 714 keeps an ordered array of active constraints during one no-guess verification. A fresh or changed constraint is ranked by rule priority and the same canonical JSON key used by the previous verifier. Completed constraints are removed. Zero-count and full-count constraints can be read from the first entry. When neither adjacent rule applies, all remaining entries share the same rank and their order matches the original subset-rule traversal. The canonical key includes the source cell ID and is unique within the board. The lookup and ordered array are local to one candidate verification.

The original baseline is 86604a57b7b52f82a42046539766ea36ff4fe3f6, the preceding draft 713 is 47be569a5105287d896e12881b38625bb57a6022, and the new draft is 599a55689d62938667b84cab110c43fb5886adb3. The new draft also contains the earlier changes from 670 and 713. A new regression test exposes three consecutive source constraints on a 14-cell row. After cell 11 reveals 10 and 12, the canonical representation of hidden cell 13 sorts before that of cell 9. The next two deductions must come from cells 12 and 10, in that order.

The main Linux and Windows series use headless Godot 4.6.3 on a single host per series. Each build runs in four fresh processes, interleaved across twelve launches. Each process runs the repository's BenchmarkMinesweeperGenerator.run_search_case with the catalog dimensions, default benchmark capabilities, and the same three seed ordinals 0, 1 and 2. Each timing includes deterministic nonce derivation, kernel initialization and the complete search to certification. Each difficulty's reported time is the median per-process sum for the three seed ordinals. The report verifies that the search outcome and logical operation and slice counts match across all samples.

The Linux public series times a center ordinary first reveal and a Debug Pack search using the production generator methods with one spec per difficulty. The selected series uses begin_debug_at_cell and the same deterministic nonce to measure a center and bottom-right Debug Pack start separately. The public tests verify the digest of the complete result and the same slice count on every revision. Slices run consecutively in these timing probes. The times exclude scheduled waits, controller input, and drawing. Ordinary first reveal bypasses this verifier. Small timing variations on that path should not be attributed to this patch.

The checks directory compares serialized complete verifier results on the original and new revisions. It enumerates all 512 three-by-three layouts and nine starts with budgets 0, 2 and 9. It also tests all 14-cell row layouts with zero, one or two mines at every start, and 257 deterministic 4×4 masks at all 16 starts. Each group has one digest computed from the ordered stream of complete responses. All seven authored fixtures and all 12 difficulty/capability combinations for certified generator frontiers are checked separately. The resume series exchanges an in-progress Expert preparation between revisions after its first slice, and the restore series checks real first-reveal save slots across both revision directions.

The trace series records clue-refresh, ordering and rule time separately from the timing runs. Rank-edit time is part of refresh. The external-sort field also includes clearing the changed-cell list and measurement overhead. Smaller source-stage times measured inside an instrumented run do not translate directly into a player action speedup.

For reproduction, copy probe.gd to tests/manual/board_solver_probe.gd in an imported disposable checkout with the appropriate native extensions. Supply the revision labels in windows.yml to final/run.sh, adapting the cloud binary and checkout paths. Use the public and selected probes for their respective public generator cases. The checks and resume scripts document the deterministic comparisons. Run python3 report.py with the raw series directories beside it to reproduce the measurements. The results describe the stated seeds, difficulties and hardware.

[Draft PR 714](https://github.com/Siuuuers/dwm/pull/714) · [Windows benchmark](https://github.com/Siuuuers/dwm/actions/runs/47334182433)

In two instrumented Linux runs of Expert seed 2, both revisions performed 3,780 checks for a deduction or a dead end. The prior revision spent 90–97 ms clearing the changed list, sorting active constraints and extracting the ordered entries. The new draft spent 32–51 ms maintaining ranks inside clue refresh. The work charged to refresh consequently rose from 153–160 ms to 170–246 ms in the traced runs. The uninstrumented series measures the net effect.

## Certified search over three seeds

| Host | Difficulty | Original | Draft 713 | Draft 714 | Original / 714 |
|---|---|---:|---:|---:|---:|
| Linux | beginner | 49.4 ms | 12.5 ms | 9.9 ms | 4.97× |
| Linux | intermediate | 1,155.9 ms | 88.9 ms | 62.7 ms | 18.43× |
| Linux | expert | 13,146.3 ms | 864.9 ms | 708.7 ms | 18.55× |
| Windows | beginner | 49.2 ms | 11.3 ms | 11.4 ms | 4.32× |
| Windows | intermediate | 1,010.9 ms | 68.6 ms | 59.0 ms | 17.14× |
| Windows | expert | 11,978.6 ms | 727.9 ms | 624.0 ms | 19.20× |

## Public generator on Linux

| Difficulty | Start | Original | Draft 713 | Draft 714 |
|---|---|---:|---:|---:|
| beginner | ordinary | 0.50 ms | 0.36 ms | 0.57 ms |
| beginner | debug | 17.43 ms | 3.57 ms | 5.12 ms |
| intermediate | ordinary | 0.93 ms | 0.61 ms | 0.61 ms |
| intermediate | debug | 192.42 ms | 14.31 ms | 16.10 ms |
| expert | ordinary | 1.69 ms | 1.36 ms | 1.84 ms |
| expert | debug | 1,405.23 ms | 88.90 ms | 90.42 ms |
| beginner | center | 51.63 ms | 9.83 ms | 7.77 ms |
| beginner | corner | 25.38 ms | 7.32 ms | 6.25 ms |
| intermediate | center | 166.39 ms | 11.99 ms | 10.73 ms |
| intermediate | corner | 179.62 ms | 14.72 ms | 10.70 ms |
| expert | center | 571.94 ms | 34.55 ms | 21.03 ms |
| expert | corner | 5,456.80 ms | 329.22 ms | 257.76 ms |

The original and new revisions matched across 19,420 complete verifier responses, all seven registered fixtures and all 12 certified generator frontiers. Each resumed the other’s serialized Expert preparation and reached the same result after 19 slices. The focused suites passed 524 assertions. Real first-reveal save-slot checks in both directions passed 334 assertions.

## Selecting the implementation

The Linux pilots compared scanning all active clues for the best adjacent clue, keeping separate actionable sets, and updating a single ranked list. Each series interleaved four runs per version. Expert three-seed totals were as follows.

- 713 to scan: 813.1 to 789.8 ms.
- scan to separate sets: 742.9 to 704.3 ms.
- separate sets to ranked list: 725.1 to 594.2 ms.

The selected-start probe records each synchronous slice duration in microseconds and logs the array after stopping the aggregate timer. longest-slices.csv gives the median of the four process maxima for each case. Slicing, logical budgets and the number of advances remain unchanged. Physical frame pacing is outside the benchmark.
