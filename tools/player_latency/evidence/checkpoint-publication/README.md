# Scene checkpoint validation during a flag press

The experimental checkpoint path remembers a successful record validation immediately after freezing that same record and verifying that every nested container is read-only. The action has already passed its command and structural checks. Later command checks still run. The candidate is 8c5908f4, based on draft #726 at 70223d7f. The original game baseline is 86604a57.

## Ordinary input measurements

Four interleaved processes per revision and host each measured twelve flag and twelve unflag presses after warmup on the same 18×18 board. Godot 4.6.3 handled synthetic pointer input through the game viewport and real owners with a fixture checkpoint adapter. Dispatch ends when viewport input returns. Draw ends at the next frame_post_draw. Values are medians of process medians in milliseconds.

| Host and action | Baseline dispatch / draw | #726 dispatch / draw | Prototype dispatch / draw |
|---|---:|---:|---:|
| Windows flag | 28.06 / 97.28 | 24.71 / 90.84 | 23.16 / 88.74 |
| Windows unflag | 27.35 / 95.26 | 25.45 / 92.17 | 23.98 / 92.08 |
| Linux flag | 22.40 / 55.29 | 17.59 / 47.49 | 17.55 / 45.45 |
| Linux unflag | 22.97 / 55.24 | 17.12 / 45.73 | 16.03 / 45.48 |

The Windows unflag dispatch ranges were disjoint. All four first-draw comparisons between #726 and the prototype had overlapping ranges. This experiment remains on a measurement branch. Physical presentation, release builds, and production checkpoint storage are outside this sample.

## Behavioral checks

A separate instrumented process for each of #726 and the prototype found two and one full structural validations respectively on every measured flag and unflag. The entire command history, including expected revisions, the public cell data and accessibility labels, matched across revisions and hosts. Flagged and unflagged frame hashes matched across revisions within each host. All 45 focused tests passed with 903 assertions. Completed and lost saves passed all eight create/load steps between the original and prototype in both directions.

Run `python report.py` to reproduce timings.csv from linux.json and windows.json and verify the counts and history digests. The benchmark workflow, PowerShell driver, patch and GUT fragments are included. [Windows measurement run](https://github.com/Siuuuers/dwm/actions/runs/47371507021)
