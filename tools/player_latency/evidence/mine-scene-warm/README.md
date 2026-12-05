# Preloading the optional Minesweeper app

The [previous first-launch trace](https://github.com/Siuuuers/dwm/tree/1c2387afdad7d4390889b96c5654b73af10800a7/tools/player_latency/evidence/desktop-mines-footer) identified synchronous scene loading as the largest measured step. The control in this study combines #685, #686, #691 and #741. The candidate adds the existing MinesweeperApp.tscn to the end of ApplicationBootstrap.BACKGROUND_RESOURCES. StartupLoader runs these optional requests one at a time after runtime setup and retains completed resources. The app's usual load and admission code still runs on click. In the filenames and CSVs 'base' is the four-draft control and 'three' is the preloading candidate. Both descend from the campaign baseline 86604a57.

## Fresh Day 1 account

Godot 4.6.3 with compatibility rendering and dummy audio. Each fresh profile reached the first caption, opened Computer, visited Contacts, Shop and Minesweeper for the first time in one of all six orders, returned Home between visits, closed, reopened and closed Computer. Each order had two matched process pairs with reversed build order. Each host ran 24 processes. Windows used release PCKs on a single windows-2022 runner; Linux used an imported project, Xvfb and llvmpipe. The comparable metric is input to first completed draw on the same host. Per-process sums exclude gaps between actions.

| Measure | Linux control → preload | Faster/lower pairs | Windows control → preload | Faster/lower pairs |
|---|---:|---:|---:|---:|
| New Account to caption, ms | 2535.01 → 2571.94 | 4/12 | 2097.05 → 2101.18 | 5/12 |
| Open desktop, ms | 120.29 → 115.66 | 7/12 | 112.63 → 114.08 | 4/12 |
| First Contacts, ms | 104.85 → 136.19 | 6/12 | 77.81 → 92.44 | 2/12 |
| First Shop, ms | 166.06 → 173.75 | 7/12 | 114.40 → 125.76 | 6/12 |
| First Minesweeper, ms | 154.12 → 134.59 | 8/12 | 117.34 → 89.87 | 8/12 |
| Minesweeper as first app, ms | 207.22 → 201.35 | 2/4 | 160.48 → 161.49 | 0/4 |
| Minesweeper as second/third app, ms | 133.25 → 86.49 | 6/8 | 115.00 → 71.42 | 8/8 |
| Three app openings, summed ms | 471.70 → 467.22 | 6/12 | 350.47 → 330.17 | 8/12 |
| All measured intervals through first close, summed ms | 3224.24 → 3255.13 | 5/12 | 2670.14 → 2647.51 | 6/12 |

### Resource state immediately before clicking Minesweeper

- linux base: 0/12 completed by StartupLoader, 0/12 active Minesweeper requests, 0/12 present in the engine cache.
- linux three: 4/12 completed by StartupLoader, 4/12 active Minesweeper requests, 4/12 present in the engine cache.
- windows base: 0/12 completed by StartupLoader, 0/12 active Minesweeper requests, 0/12 present in the engine cache.
- windows three: 4/12 completed by StartupLoader, 4/12 active Minesweeper requests, 4/12 present in the engine cache.

## Existing Day 7 manual save

A separate six-pair comparison per host opened a restored challenge three times. The two builds used the same profile, saved line and original manual-slot bytes. This route does not use the desktop Minesweeper app. Memory is Godot's reported static allocation in MiB, not process RSS or video memory. Resource counts are the engine's live resource count when sampled. The runner timings and counters include all normal engine activity.

| Measure | Linux control → preload | Faster/lower pairs | Windows control → preload | Faster/lower pairs |
|---|---:|---:|---:|---:|
| Load through fully revealed caption, ms | 268.97 → 280.92 | 3/6 | 239.81 → 231.01 | 4/6 |
| First challenge click to draw, ms | 146.46 → 129.20 | 4/6 | 164.07 → 167.88 | 2/6 |
| Load through first challenge draw, ms | 512.95 → 511.99 | 3/6 | 478.15 → 478.12 | 2/6 |
| Static memory at first challenge, MiB | 109.31 → 109.31 | 1/6 | 96.42 → 96.42 | 0/6 |
| Resource count at first challenge | 350.00 → 350.00 | 1/6 | 350.00 → 350.00 | 0/6 |

## Equivalence checks

The fresh runs compared visible controls, accessibility names, enabled and focus states, focused control identity, Home navigation and final caption. Two separately rendered Linux visit orders compared Minesweeper public board state, footer controls and exact app/footer pixels. The Day 7 runs checked all three challenge captures, focus, caption and original slot bytes. Native speech and physical scan-out were outside these measurements.

- base passed 88 bootstrap and Minesweeper app/panel/grid tests (3686 assertions).
- three passed 88 bootstrap and Minesweeper app/panel/grid tests (3687 assertions).

[Day 1 Windows job](https://github.com/Siuuuers/dwm/actions/runs/47466826366)

[Day 7 Windows job](https://github.com/Siuuuers/dwm/actions/runs/47466899176)

Set HISTORY_GAME to a disposable imported original checkout, GODOT_BIN and XVFB_BIN to the matching executables, and HISTORY_FIXTURE to the Day 7 issuer-title-profile at 95bb4f87. Run measure.sh then followup.sh. analyze.py, verify.py and check-pixels.py check the captured results. The two windows directories include the packaged release workflows and drivers.

## Decision

Keep the optional background request experimental. Across 12 fresh pairs per platform it reduced median first Minesweeper draw from 154.12 to 134.59 ms on Linux and 117.35 to 89.87 ms on Windows. When another app preceded Minesweeper, the median dropped from 133.25 to 86.49 ms on Linux and 115.00 to 71.42 ms on Windows. When Minesweeper was the first app, Windows was slower in all four pairs and Linux improved in two. Preloading completed before the Minesweeper click in only four of twelve candidate sessions per host. Windows Contacts was slower in ten of twelve pairs, and total measured time from New Account through first close was faster in only five of twelve Linux pairs and six of twelve Windows pairs. The restored Day 7 load through the first challenge had mixed paired results.

Four additional matched Linux restores waited for optional loading to finish after closing the Day 7 challenge. The candidate retained the unused Minesweeper scene in all four processes. At that point Godot reported four more resources and approximately 0.57 MiB more static allocation on the median. All eight runs retained their original manual-slot bytes.
