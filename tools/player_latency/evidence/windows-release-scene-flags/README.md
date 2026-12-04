# Flagging the 18×18 scene board in Windows release builds

Two Windows 2022 cloud runners independently exported baseline 86604a57, #726 (70223d7f) and #692 plus #726 (f7e295de). Each runner launched four interleaved processes per revision. Every trial used the same Godot 4.6.3 release executable hash, the GL compatibility renderer, a 1280×720 viewport and a measurement scene in the export pack.

The fixture uses the game’s panel, board, input handling, profile and physical owner with an in-memory checkpoint adapter and a fixed 36-mine layout. It reveals cell 323, selects flag mode and sends 26 alternating pointer presses to the first flaggable cell. One flag and one unflag warm up each process. The other 24 presses are timed. The release follows the drawn-frame timestamp.

## Median input time in milliseconds

Dispatch ends when input handling returns. First draw ends at the following frame_post_draw. Each result is the median of four per-process medians from 12 measurements of that action.

| Runner | Action | Endpoint | Baseline | #726 | Combined |
|---|---|---|---:|---:|---:|
| One | flag | dispatch | 14.69 | 11.74 | 11.23 |
| One | flag | first draw | 49.26 | 46.62 | 45.69 |
| One | unflag | dispatch | 14.58 | 11.80 | 11.22 |
| One | unflag | first draw | 49.04 | 46.04 | 45.65 |
| Two | flag | dispatch | 18.44 | 14.69 | 14.01 |
| Two | flag | first draw | 61.16 | 57.21 | 57.30 |
| Two | unflag | dispatch | 18.65 | 14.69 | 14.02 |
| Two | unflag | first draw | 61.85 | 57.23 | 57.09 |

Command and revision history, the affected public cell, and accessibility labels matched across runs. The flagged and unflagged pixel hashes differed from each other and matched across revisions on each runner. The test samples full viewport pixels for the warmup pair. It checks the public mark and command for every press.

The measurements cover rendered input in a fixed scene fixture. The live story entry route, production save storage, hardware input and display scanout remain outside this sample. The separate saved-game Windows release study covers a Day 1 desktop 8×8 board.

Run `python report.py` to regenerate timings.csv and by-position.csv from trials.json. The latter splits the 12 timed presses for each action into three ordered groups of four. For the full run, place probe.gd and probe.tscn at tools/scene_release.gd and tools/scene_release.tscn and use workflow.yml. [Windows workflow](https://github.com/Siuuuers/dwm/actions/runs/47376112744)
