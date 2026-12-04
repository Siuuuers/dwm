# Challenge background queue order

The candidate moves the Challenge panel from fourth to first in the existing five-resource background queue. This experiment compares commit `86604a57` with `14915c5464f486c2cd1c4af92d20d8bfe3051aa7`. Both use Godot 4.6.3. The resource set and gameplay timing are identical.

| Host | Title action | Day | Click to first drawn surface, ms | Faster pairs | New Acc or Load to first drawn surface, ms | Faster pairs |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Linux | ready | 1 | 133 → 136 | 2/6 | 709 → 675 | 3/6 |
| Linux | ready | 7 | 143 → 88 | 6/6 | 610 → 468 | 5/6 |
| Linux | early | 1 | 132 → 124 | 2/4 | 3055 → 2936 | 2/4 |
| Linux | early | 7 | 170 → 98 | 4/4 | 621 → 547 | 4/4 |
| Windows | ready | 1 | 101 → 93 | 4/6 | 395 → 405 | 2/6 |
| Windows | ready | 7 | 130 → 74 | 6/6 | 370 → 317 | 5/6 |

The first Day 7 board appeared sooner in all 16 matched pairs. On Windows, the Day 1 New Acc to launcher journey took longer in four of six pairs. Repeated visits showed little change. The queue snapshot confirms why the two paths differ. Prioritizing the Challenge makes it ready before the first click but also delays readiness of the launcher used on Day 1. The change remains on the experiment branch.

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
| Linux | ready | 1 | 0/6 → 6/6 | 6/6 → 0/6 |
| Linux | ready | 7 | 0/6 → 6/6 | 6/6 → 0/6 |
| Linux | early | 1 | 0/4 → 4/4 | 4/4 → 0/4 |
| Linux | early | 7 | 0/4 → 4/4 | 4/4 → 0/4 |
| Windows | ready | 1 | 0/6 → 6/6 | 6/6 → 2/6 |
| Windows | ready | 7 | 0/6 → 6/6 | 6/6 → 2/6 |

The seven-day headless journey passed 3,456 assertions. The Windows packaged opening and fresh-process save restoration check passed. The isolated checks cover the named actions and checkpoints.

Run `python3 report.py` beside the archived data to verify the records and rebuild the four CSVs. See `player/` and `early/` for the Linux input and runner scripts, and `windows.yml` and `windows.ps1` for the packaged comparison. Queue observations are sampled immediately before the first Computer click.

[Packaged smoke](https://github.com/Siuuuers/dwm/actions/runs/47401234188) · [Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/47401888221)
