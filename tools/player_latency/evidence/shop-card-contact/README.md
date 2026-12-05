# Skipping inactive Shop card contact resets

From a fresh English profile on 86604a57, the driver opens New Account, waits for the first drawn story line, opens Computer, visits Contacts, returns Home and opens Shop. It sends pointer events to each of the eight authored cards in order, starting with the card after the initial selection and returning to that first card. It does two complete circuits per process, returns Home, closes Computer and verifies the original line. No purchase or artificial registration is involved.

The experimental ShopItemBox setter skips queue_redraw when the assigned selection flag equals its current value. In addition the candidate exits cancel_contact before toggling disabled or queuing a redraw when the card has no held pointer, hover, keyboard focus or native pressed state. The previous setter-only experiment still drew eight cards on all 16 selections. Each host ran six fresh matched process pairs in alternating order. For each process, take the median of 16 selections. The table reports the median across six processes per build and the median of the six within-pair differences. A negative difference favors the candidate. Godot 4.6.3 ran with dummy audio and compatibility rendering. Linux used Xvfb and llvmpipe, and the Windows release PCKs ran on one windows-2022 runner using the same Godot console executable. Each measured action begins immediately before the pointer motion, press and release and ends at the first completed draw.

| Host | Measurement | Baseline (ms) | Candidate (ms) | Paired change (ms) | Candidate faster |
|---|---|---:|---:|---:|---:|
| linux | dispatch | 1.181 | 1.18 | -0.007 | 4/6 |
| linux | draw | 26.379 | 27.127 | 0.896 | 2/6 |
| windows | dispatch | 1.468 | 1.472 | -0.008 | 4/6 |
| windows | draw | 29.928 | 29.866 | -0.063 | 6/6 |

## What the redraw change affected

- base produced 8 card draw signals on 16 of 16 visits.
- guard produced 2 card draw signals on 16 of 16 visits.

Two separate Linux runs counted draw signals and hashed the first drawn image of each of the eight card rectangles at each selection. All 128 paired pixel hashes matched. The timing runs omitted counters and image readback. Every process matched selected item, name, description, quantity, price, buy accessibility text, focus and scroll offset. Each card was visited twice in its normal UI. Native assistive speech, physical input and scan-out were outside this measurement.

- base passed 118 Shop tests with 7147 assertions.
- guard passed 118 Shop tests with 7147 assertions.

[Windows release workflow](https://github.com/Siuuuers/dwm/actions/runs/47463503595)

For reproduction, set HISTORY_GAME to a disposable imported baseline checkout with Godot 4.6.3, and set GODOT_BIN and XVFB_BIN to the matching Linux binaries. Run measure.sh, followed by compare-checks.sh. The windows directory contains the release workflow and driver. Run analyze.py to verify equivalent actions and generate the CSV files.

## Decision

Keep the two guards experimental. The first drawn frame required two card draws on each of 16 instrumented Linux selections, down from eight, with matching pixels at all 128 comparisons. The extra focus-loss and held-key tests passed on both builds. Median input dispatch differed by under 0.01 ms on each host. On Windows the candidate reached the first completed frame sooner in all six paired runs, with a median paired saving of 0.063 ms. On Linux the candidate was slower in four pairs, with a median paired increase of 0.896 ms. The reduction in ShopItemBox draw calls did not produce a repeatable speedup across hosts.

The Windows baseline in this job had a different frame time from the previous job. Both builds compared here used one runner, the same engine, equivalent release exports and identical player inputs. Cross-job frame times are unsuitable for attributing a gain to either guard.
