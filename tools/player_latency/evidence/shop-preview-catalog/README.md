# Purchase eligibility while browsing the Day 1 Shop

Baseline is 86604a57. Six independent baseline Godot 4.6.3 Linux sessions traced seven parts of GameState purchase preparation while browsing all eight public items at the first story line. The trace added wall-clock probes around calls. Each trace session interleaved a different selection, a repeat click and an idle frame in one of six orders. Each condition covered two circuits of the eight products. The report uses a median per process followed by a median across six processes. Local catalog lookup, typed consequence equality and context capture were each small contributors to the previous aggregate purchase check.

## Baseline Linux timings in microseconds

| action | method | median_calls | median_inclusive_us |
|---|---|---|---|
| change | capture_consequence | 1.0 | 10.0 |
| change | catalog | 1.0 | 34.5 |
| change | context | 1.0 | 36.0 |
| change | desktop_view | 1.0 | 17.25 |
| change | gameplay_view | 1.0 | 14.5 |
| change | rules | 1.0 | 26.75 |
| change | typed_equality | 1.0 | 37.5 |

## Candidate

DataCatalog caches the six items with fixed currency, price and effect rows on their first detail lookup. It duplicates the dictionary and nested effects before handing details to another caller. Unknown IDs and the three entries backed by the Minesweeper registry follow the original lookup path. The candidate uses the original purchase rules, commit logic, rendering, saves and timing settings.

In a separate comparison, each host ran six fresh baseline/candidate pairs in alternating order. The driver creates a new account, visits Contacts, opens the Shop, and inspects all eight items twice by pointer before returning to the same story line. The lookup loop follows the last timed selection, using a new catalog in the same process, warmed once for each item. Each family was queried 200 times per member. Each process checked that a caller can change its returned price and clear its effects without altering the following result. Full records, checksums and missing-item behavior matched the baseline. Windows release PCKs ran with the same console binary on a single runner. Linux used an imported project, Xvfb and llvmpipe.

### Isolated detail lookup in microseconds per call

| host | family | baseline_us | candidate_us | ratio | faster_pairs |
|---|---|---|---|---|---|
| linux | fixed | 4.215 | 1.8088 | 2.33 | 6 |
| linux | registry | 9.19 | 9.6283 | 0.954 | 2 |
| windows | fixed | 8.8342 | 4.2754 | 2.066 | 6 |
| windows | registry | 13.075 | 19.9083 | 0.657 | 1 |

### Selection input and first completed draw in milliseconds

| host | metric | baseline_ms | candidate_ms | paired_change_ms | faster_pairs |
|---|---|---|---|---|---|
| linux | dispatch | 1.173 | 1.161 | 0.006 | 2 |
| linux | draw | 25.268 | 24.768 | 0.691 | 2 |
| windows | dispatch | 1.734 | 1.783 | 0.051 | 1 |
| windows | draw | 29.525 | 29.53 | 0.013 | 2 |

A separate six-pair Linux comparison called the mounted Shop provider for quantities one and two, covering fixed items, registered items, Supportz and a missing item. It repeated each combination 32 times. The result dictionary for every call matched its original baseline equivalent. The entire captured run snapshot compared equal before and after each batch. The starting balances made these preview cases refusals. The isolated transaction test funded an accepted purchase, retried the command, saved and loaded it. The first baseline transaction run logged a native speech error on opening Settings during the test. With a test-only unavailable speech backend, the same baseline and candidate both completed the transaction suite. This second benchmark measures the purchase eligibility API, including session admission, lookup and purchase rules. The registry-and-unknown group includes the cheaper unknown-ID rejection.

### Mounted purchase eligibility in microseconds per call

| family | base_us | candidate_us | ratio | faster_pairs |
|---|---|---|---|---|
| fixed | 53.9635 | 46.1484 | 1.169 | 6 |
| registry_and_unknown | 48.1875 | 44.541 | 1.082 | 6 |

## Linux Shop regressions

| variant | tests | assertions |
|---|---|---|
| base | 134 | 7335 |
| guard | 134 | 7335 |

### Isolated purchase, duplicate, save and load

| variant | tests | assertions |
|---|---|---|
| base | 1 | 86 |
| guard | 1 | 86 |

Each of the 128 Linux card pixel comparisons matched. All timed browsing sessions matched captured product details, accessible copy, quantity, focus and scroll. Synthetic input and software rendering cannot establish physical display or screen-reader timing.

[Windows job](https://github.com/Siuuuers/dwm/actions/runs/47464497738)

## Reproduction

Use separate disposable imported checkouts of the baseline. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN. Run phases/measure.sh, comparison/measure.sh, comparison/compare-checks.sh and eligibility/measure.sh sequentially. windows/ contains the release benchmark workflow and trial driver. With the logs present, run analyze.py phases, comparison/analyze.py, lookup.py, verify-eligibility.py and verify-windows.py.

## Decision

Retain the catalog cache as an experiment. All six pairs on each host favored reuse for warmed fixed-item lookups. Median calls fell from 4.22 to 1.81 µs on Linux and 8.83 to 4.28 µs on Windows. For registry-backed records, where the extra cache check misses, the median rose from 9.19 to 9.63 µs on Linux and 13.08 to 19.91 µs on Windows. The timings include every cost within the lookup call. They do not isolate the cost of a dictionary miss.

A player browsing these eight cards saw no consistent improvement. The candidate reached the first completed frame sooner in two of six pairs on either host. The Windows draw medians were 29.525 and 29.530 ms. Linux medians were 25.268 and 24.768 ms, but the within-pair median moved 0.691 ms slower. We did not propose this candidate for the game branch.
