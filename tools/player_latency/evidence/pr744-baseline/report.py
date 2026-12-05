import csv
from pathlib import Path
p=Path(__file__).resolve().parent
def records(f):
    with (p/f).open() as src:
        return list(csv.DictReader(src))
print("""# PR 744 alone against its parent

The control is 86604a57. The candidate contains only the two changed production scripts from 90f1b93f, the head of PR #744. Both builds use the game's ordinary release settings. The participant starts a new account and visits Contacts, Shop and Minesweeper through their desktop launcher buttons, then closes and reopens the desktop. A separate workload also clicks Intermediate, Expert and Beginner in sequence on Minesweeper's difficulty register. Each workload tested six launcher orders, with two paired repetitions per order and reversed variant order. Each process used fresh app data.

## Player input to drawn frame

Each row has twelve matched pairs. The sum of three switches excludes time between clicks. The paired column counts observations where the candidate was faster. Compare results within each host and workload. Windows used one cloud runner per workload with Godot 4.6.3 and release PCKs, Linux used the imported checkout with the same engine and a software renderer. The submissions for each pair used equivalent work on the same host.

| Host | Action | Baseline median (ms) | PR median (ms) | Median paired change (ms) | Faster pairs |
|---|---|---:|---:|---:|---:|""")
routes=records('summary.csv'); tiers=records('tiers/summary.csv')
for host in ('linux','windows'):
    row,=[r for r in routes if r['host']==host and r['scope']=='all' and r['metric']=='minesweeper']
    print(f"| {host} | First opening | {float(row['baseline_ms']):.2f} | {float(row['candidate_ms']):.2f} | {float(row['paired_change_ms']):+.2f} | {row['faster_pairs']}/12 |")
    for tier in ('intermediate','expert','beginner','sum'):
        r,=[r for r in tiers if r['host']==host and r['tier']==tier and r['metric']=='draw']
        print(f"| {host} | {tier.title()} | {float(r['base_ms']):.2f} | {float(r['candidate_ms']):.2f} | {float(r['paired_delta_ms']):+.2f} | {r['faster_pairs']}/12 |")
print("""
Both variants completed all 96 routes. Checks compared app controls, keyboard focus and the final dialogue state. Each difficulty route also compared the SHA-256 of the complete public panel view and focused control after each of the three switches. The covered boards contained 256, 484 and 64 cells respectively. This exercises pre-reveal tier changes. It does not exercise save restoration, mid-round decisions or a full campaign.

## Where the route spends time
""")
for row in records('route-budget.csv'):
    if row['variant']=='base':
        print(f"On {row['host']}, the median baseline process spent {float(row['new_account_percent']):.1f}% of measured action time from New Account to the first caption, and {float(row['minesweeper_percent']):.1f}% on first opening Minesweeper. Eliminating that entire opening while holding every other measured action constant gives a modeled {float(row['speedup_if_minesweeper_open_were_free']):.3f}× speedup.\n")
print("""The budget sums ten input-to-draw observations plus New Account to first caption. It excludes time before the New Account click and time between actions. Intentional timing, background resource work and frame scheduling remain inside the measured intervals. Percentages and modeled speedups are medians of per-process values. They describe these Day 1 routes only.

Check the evidence with `python3 analyze.py`, `python3 route-budget.py`, `python3 tiers/analyze.py`, and both copies of verify-windows.py. The Windows job receipts identify the original runner logs and exported pack hashes. Raw Linux measurements came from an imported disposable git archive of the baseline. The source verification receipt records checks on the restored checkout. The first attempt at the difficulty driver hit a duplicate local variable declaration. All difficulty results use the corrected driver.

The earlier layout-only benchmark on four desktop drafts measured 6.11 → 3.33 ms on Linux and 2.05 → 1.76 ms on Windows. These direct player measurements have a different scope. [Layout measurements](https://github.com/Siuuuers/dwm/tree/920b41b26b56a4abbfdfa0a0924f64751720533b/tools/player_latency/evidence/mine-sheet-install)""")
