# PR 744 alone against its parent

The control is 86604a57. The candidate contains only the two changed production scripts from 90f1b93f, the head of PR #744. Both builds use the game's ordinary release settings. The participant starts a new account and visits Contacts, Shop and Minesweeper through their desktop launcher buttons, then closes and reopens the desktop. A separate workload also clicks Intermediate, Expert and Beginner in sequence on Minesweeper's difficulty register. Each workload tested six launcher orders, with two paired repetitions per order and reversed variant order. Each process used fresh app data.

## Player input to drawn frame

Each row has twelve matched pairs. The sum of three switches excludes time between clicks. The paired column counts observations where the candidate was faster. Compare results within each host and workload. Windows used one cloud runner per workload with Godot 4.6.3 and release PCKs, Linux used the imported checkout with the same engine and a software renderer. The submissions for each pair used equivalent work on the same host.

| Host | Action | Baseline median (ms) | PR median (ms) | Median paired change (ms) | Faster pairs |
|---|---|---:|---:|---:|---:|
| linux | First opening | 150.79 | 155.29 | +0.20 | 6/12 |
| linux | Intermediate | 122.24 | 113.00 | -11.86 | 10/12 |
| linux | Expert | 106.64 | 100.67 | -7.70 | 8/12 |
| linux | Beginner | 46.76 | 49.61 | -0.75 | 7/12 |
| linux | Sum | 278.73 | 256.84 | -21.15 | 9/12 |
| windows | First opening | 95.72 | 95.53 | +0.01 | 6/12 |
| windows | Intermediate | 64.57 | 64.74 | -0.35 | 7/12 |
| windows | Expert | 94.58 | 95.33 | +1.62 | 3/12 |
| windows | Beginner | 39.50 | 39.82 | +0.90 | 5/12 |
| windows | Sum | 199.53 | 199.36 | +1.39 | 4/12 |

Both variants completed all 96 routes. Checks compared app controls, keyboard focus and the final dialogue state. Each difficulty route also compared the SHA-256 of the complete public panel view and focused control after each of the three switches. The covered boards contained 256, 484 and 64 cells respectively. This exercises pre-reveal tier changes. It does not exercise save restoration, mid-round decisions or a full campaign.

## Where the route spends time

On linux, the median baseline process spent 74.9% of measured action time from New Account to the first caption, and 4.0% on first opening Minesweeper. Eliminating that entire opening while holding every other measured action constant gives a modeled 1.041× speedup.

On windows, the median baseline process spent 74.4% of measured action time from New Account to the first caption, and 4.3% on first opening Minesweeper. Eliminating that entire opening while holding every other measured action constant gives a modeled 1.045× speedup.

The budget sums ten input-to-draw observations plus New Account to first caption. It excludes time before the New Account click and time between actions. Intentional timing, background resource work and frame scheduling remain inside the measured intervals. Percentages and modeled speedups are medians of per-process values. They describe these Day 1 routes only.

Check the evidence with `python3 analyze.py`, `python3 route-budget.py`, `python3 tiers/analyze.py`, and both copies of verify-windows.py. The Windows job receipts identify the original runner logs and exported pack hashes. Raw Linux measurements came from an imported disposable git archive of the baseline. The source verification receipt records checks on the restored checkout. The first attempt at the difficulty driver hit a duplicate local variable declaration. All difficulty results use the corrected driver.

The earlier layout-only benchmark on four desktop drafts measured 6.11 → 3.33 ms on Linux and 2.05 → 1.76 ms on Windows. These direct player measurements have a different scope. [Layout measurements](https://github.com/Siuuuers/dwm/tree/920b41b26b56a4abbfdfa0a0924f64751720533b/tools/player_latency/evidence/mine-sheet-install)

## Inside a difficulty switch

Two additional sets of six Linux baseline processes used the same synthetic mouse events delivered to the normal game controls. The first trace recorded nested method intervals during synchronous input dispatch. The second split grid rebuilding into batches. Each trace matched the public board hashes and focus of its corresponding ordinary run. The spans do not include rendering after dispatch. Instrumentation affects elapsed time, so these breakdowns locate expensive work and are excluded from the before-and-after timings.

The method trace identifies grid presentation as the largest measured method by exclusive median time at each tier. Inspect profile/summary.txt and grid/summary.txt for the first four costs per tier. The remainder labeled “other dispatch” includes all untraced work. Use the raw span timestamps and per-order CSVs for individual runs.
PR #744 alone versus 86604a57 in twelve paired Day 1 routes per host. The combined Intermediate, Expert and Beginner switches took a median 278.73 to 256.84 ms on Linux (9/12 faster) and 199.53 to 199.36 ms on Windows (4/12 faster). First Minesweeper opening was faster in 6/12 pairs per host. Every fully projected board digest and focus matched after each difficulty switch.
