# Fresh Day 1 follow-up for draft PR #742

This follow-up compares baseline 86604a57 with f28efd53 on one Linux cloud machine. The first comparison used six processes per revision and showed slower medians for New Account and first Contacts. This independent run used twelve new processes per revision. Each adjacent pair included both revisions. Six pairs started with the baseline and six with the draft. A fixed random seed of 742 shuffled the pair order before running.

| Day 1 action | Original medians, baseline → draft | Repeat medians, baseline → draft | Median paired change, with bootstrap interval | Slower pairs |
|---|---:|---:|---:|---:|
| New Account through first caption | 2358.9 → 2531.4 ms | 2433.7 → 2461.9 ms | -0.7 ms (-80.5 to +81.7) | 6/12 |
| Click Contacts through first drawn frame | 262.7 → 289.6 ms | 280.3 → 273.3 ms | -13.4 ms (-33.4 to +29.4) | 5/12 |
| Open desktop through first drawn frame | 114.9 → 112.6 ms | 113.0 → 111.0 ms | -0.0 ms (-6.7 to +5.2) | 6/12 |

Each paired change subtracts baseline from draft within a pair. The descriptive 95% intervals use 20,000 bootstrap resamples of twelve pairs. Host load, graphics contention and filesystem caches can vary. These intervals apply to this workload on this machine. All ten desktop actions, including Home, close and reopen, are in summary.csv.

## Workload and checks

Godot 4.6.3, compatibility renderer, llvmpipe, Xvfb at 1280×800, dummy audio and a new game-data directory per process. New Account is clicked on the first interactive title frame, before runtime readiness. The driver waits for the authored caption, opens the desktop, visits Contacts, Shop and Minesweeper, returns Home between apps, then closes, reopens and closes the desktop. All 24 processes matched the earlier baseline run for six launcher controls and their focus modes, app titles, Home labels, app focus, opening caption ID and hash, and focus after closing. The timed runs used the unmodified baseline and draft.

Three additional processes per route traced the query that decides whether to promote the challenge panel. On Day 1 the query returned false in every run. On restored Day 7 it returned true in every run. All restored runs retained the saved caption and original manual slot bytes. The trace times cover only the query, excluding log output and queue manipulation.
- Fresh query duration was 5–6 µs.
- Restored query duration was 5–6 µs.

Use a disposable imported checkout with both revisions available. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN, then run bash verify.sh and python3 report.py. For the diagnostic runs, also point HISTORY_FIXTURE at tests/manual/issuer-title-profile from commit 95bb4f87, fetch the diagnostic revision from this evidence branch, then run bash diagnostic/check.sh and python3 diagnostic/report.py.
