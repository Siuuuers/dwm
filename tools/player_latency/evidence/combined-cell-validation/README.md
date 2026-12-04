# Cell validation on the 18×18 scene challenge

Combined commit f7e295de merges the public cell validator from #692 with the scene and renderer changes in #726. The diff from #726 affects only MinesweeperCell.gd. This comparison uses the original baseline 86604a57, #726 at 70223d7f, and the combined revision. The checkpoint publication experiment is a separate branch.

## Rendered flag input

Godot 4.6.3 ran four interleaved editor processes per revision on each cloud host. After warmup each process measured 12 flags and 12 unflags using synthetic viewport pointer presses, the actual panel and game owners, and a fixture checkpoint adapter. All revisions produced the same command history, public cell state and accessibility label digests. Flagged and unflagged viewport hashes matched within each host. Each table entry gives dispatch / first draw, in milliseconds, as medians of process medians.

| Host and action | Baseline | #726 | Combined |
|---|---:|---:|---:|
| Windows flag | 21.35 / 63.59 | 19.46 / 59.61 | 18.22 / 58.62 |
| Windows unflag | 20.56 / 64.03 | 19.95 / 61.06 | 18.01 / 57.19 |
| Linux flag | 22.73 / 52.11 | 17.58 / 48.35 | 16.21 / 44.53 |
| Linux unflag | 21.96 / 50.93 | 17.31 / 47.47 | 16.23 / 45.14 |

The combined Windows unflag dispatch range sat below every #726 trial. All four first-draw ranges overlapped with #726. The original and combined Windows first-draw ranges were disjoint for both actions. Release executables, physical input, display scanout and real checkpoint storage latency are outside this experiment.

## Board-size comparison

The Linux GUT fixture called the game grid validator 100 times per size per process on a writable board with covered, flagged, numbered and revealed cells. Each process then corrupted the last cell and verified rejection. Four independent processes per revision. Median milliseconds per complete board validation follow.

| Cells | Baseline | #726 | Combined |
|---:|---:|---:|---:|
| 64 | 0.537 | 0.529 | 0.400 |
| 144 | 1.092 | 1.234 | 0.914 |
| 324 | 2.584 | 2.570 | 2.064 |

All 45 focused tests passed with 903 assertions. Completed and lost save routes passed each of eight create/load checks in both directions between the original baseline and the combined revision.

Run `python report.py` to reproduce both CSV files and verify recorded parity. The benchmark fragments append to tests/scene/test_scene_challenge_panel.gd in a disposable checkout. The Windows workflow and driver are included. [Windows run](https://github.com/Siuuuers/dwm/actions/runs/47372630896)
