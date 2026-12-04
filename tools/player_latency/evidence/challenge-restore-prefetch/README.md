# Challenge preloading for the selected checkpoint

The candidate asks the existing loader to prioritize the Challenge panel when preparing a selected save with an active Challenge and a saved reading boundary of control. New games and ordinary line restores follow the original queue order. The actual click still goes through the game’s command validation. This experiment compares commit `86604a57` with `1b4b20edaa399f153ee290a8ad4f59152d640fb3`. Both use Godot 4.6.3. The resource set and gameplay timing are identical.

| Host | Title action | Day | Click to first drawn surface, ms | Faster pairs | New Acc or Load to first drawn surface, ms | Faster pairs |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Linux | ready | 1 | 97 → 147 | 1/4 | 614 → 645 | 1/4 |
| Linux | ready | 7 | 144 → 94 | 4/4 | 623 → 551 | 3/4 |
| Linux | early | 1 | 127 → 107 | 2/4 | 2926 → 2865 | 2/4 |
| Linux | early | 7 | 141 → 89 | 4/4 | 575 → 532 | 3/4 |
| Windows | ready | 1 | 73 → 79 | 2/6 | 330 → 347 | 1/6 |
| Windows | ready | 7 | 78 → 60 | 6/6 | 286 → 316 | 0/6 |

Selecting a saved Challenge for preloading shortened the first Computer click in all 14 matched Day 7 pairs. On packaged Windows, all six pairs took longer from selecting Load to seeing the board. The wait from Load to the fully revealed caption rose from 139 to 178 ms, and the median largest observed frame gap grew from 101 to 138 ms. The launcher was ready on every Day 1 first click on both revisions. We kept the change on the measurement branch because the complete Windows restore became slower.

The first click opens the six-button Computer launcher on Day 1. It opens the Challenge board on this restored Day 7 checkpoint. Each process also closed and reopened the surface twice. Tables report medians across processes. For repeated visits, each process contributes the median of its two visits. Each build starts once per pair and day. Build and day order alternate between pairs. The CSVs include the median of matched time differences and faster-pair counts.

## Timing and checks

The ready series clicked the first drawn title after runtime initialization. The early series clicked the first drawn title with the applicable button enabled. All early observations recorded runtime readiness as False. Each run used a new isolated profile copied from the same English Day 7 fixture, or an empty Day 1 profile. The harness waits for the original caption to finish revealing and then waits four process frames and a draw before clicking Computer. The journey includes that wait. The timed click ends on the next post-draw callback. Engine-to-draw starts at the engine tick origin. Native OS launch time and physical monitor presentation are outside that interval.

Linux used an imported checkout, Xvfb and Mesa llvmpipe. Windows used the release PCK from each verified export with the checksum-pinned standard Windows Godot executable for the external input harness. Both builds ran on the same machine within each platform series. These runs used dummy audio. Native screen reader output and hardware-rendered frame delivery remain unmeasured.

The original caption and six launcher accessibility names, keyboard focus, Home, Rules, Flag, focused cell, legal action, 64-cell board digest, unchanged revision, and original manual save bytes were checked. The following table counts distinct first-board crop digests for each host across both builds.

| Host | Distinct crop digests |
| --- | ---: |
| Linux | 1 |
| Windows | 1 |

| Host | Title | Day | Challenge ready at first click, baseline → candidate | Launcher ready at first click, baseline → candidate |
| --- | --- | ---: | --- | --- |
| Linux | ready | 1 | 0/4 → 0/4 | 4/4 → 4/4 |
| Linux | ready | 7 | 0/4 → 0/4 | 4/4 → 4/4 |
| Linux | early | 1 | 0/4 → 0/4 | 4/4 → 4/4 |
| Linux | early | 7 | 0/4 → 1/4 | 4/4 → 4/4 |
| Windows | ready | 1 | 0/6 → 0/6 | 6/6 → 6/6 |
| Windows | ready | 7 | 0/6 → 6/6 | 6/6 → 6/6 |

The seven-day headless journey passed 3,456 assertions. The Windows packaged opening and fresh-process save restoration check passed. The isolated checks cover the named actions and checkpoints.

Run `python3 report.py` beside the archived data to verify the records and rebuild the five CSVs. See `player/` and `early/` for the Linux input and runner scripts, and `windows.yml` and `windows.ps1` for the packaged comparison. Queue observations are sampled immediately before the first Computer click.

[Packaged smoke](https://github.com/Siuuuers/dwm/actions/runs/47402812712) · [Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/47403463866)

## Identical-build check

Each pair launched the original Day 1 build twice on Linux after runtime startup. A and B are labels for the same revision. The signed differences below are B minus A. This is a separate series and cannot be subtracted from the candidate timings.

| Metric | Pair 1, ms | Pair 2, ms | Pair 3, ms | Pair 4, ms |
| --- | ---: | ---: | ---: | ---: |
| draw | +63.8 | -2.5 | -72.2 | +53.8 |
| load_to_draw | +66.0 | -119.5 | -180.3 | +132.5 |

The two-process Computer regression created a save, restored its original board, caption, profile and slot digest in a fresh process, and then continued the board. Each build used its own isolated profile. Run `python3 connected/verify.py` to compare the create/load records. The focused restore-participant suite also passed.
