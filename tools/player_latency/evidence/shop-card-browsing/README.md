# Browsing the Day 1 Shop catalog

From a fresh English profile on 86604a57, the driver opens New Account, waits for the first drawn story line, opens Computer, visits Contacts, returns Home and opens Shop. It sends pointer events to each of the eight authored cards in order, starting with the card after the initial selection and returning to that first card. It does two complete circuits per process, returns Home, closes Computer and verifies the original line. No purchase or artificial registration is involved.

The experimental ShopItemBox setter skips queue_redraw when the assigned selection flag equals its current value. That flag is assigned on every card when the Shop renders a new selection. Each host ran six fresh matched process pairs in alternating order. For each process, take the median of 16 selections. The table reports the median across six processes per build and the median of the six within-pair differences. A negative difference favors the candidate. Godot 4.6.3 ran with dummy audio and compatibility rendering. Linux used Xvfb and llvmpipe, and the Windows release PCKs ran on one windows-2022 runner using the same Godot console executable. Each measured action begins immediately before the pointer motion, press and release and ends at the first completed draw.

| Host | Measurement | Baseline (ms) | Candidate (ms) | Paired change (ms) | Candidate faster |
|---|---|---:|---:|---:|---:|
| linux | dispatch | 1.186 | 1.178 | -0.031 | 4/6 |
| linux | draw | 25.4 | 27.896 | 2.897 | 2/6 |
| windows | dispatch | 0.951 | 0.941 | -0.023 | 4/6 |
| windows | draw | 14.298 | 14.305 | 0.008 | 2/6 |

## What the redraw change affected

- base produced 8 card draw signals on 16 of 16 visits.
- guard produced 8 card draw signals on 16 of 16 visits.

Two separate Linux runs counted draw signals and hashed the first drawn image of each of the eight card rectangles at each selection. All 128 paired pixel hashes matched. The timing runs omitted counters and image readback. Every process matched selected item, name, description, quantity, price, buy accessibility text, focus and scroll offset. Each card was visited twice in its normal UI. Native assistive speech, physical input and scan-out were outside this measurement.

- base passed 116 Shop tests with 7139 assertions.
- guard passed 116 Shop tests with 7139 assertions.

[Windows release workflow](https://github.com/Siuuuers/dwm/actions/runs/47463071602)

For reproduction, set HISTORY_GAME to a disposable imported baseline checkout with Godot 4.6.3, and set GODOT_BIN and XVFB_BIN to the matching Linux binaries. Run measure.sh, followed by compare-checks.sh. The windows directory contains the release workflow and driver. Run analyze.py to verify equivalent actions and generate the CSV files.

## Decision

Keep the setter change experimental. Across all 16 separately instrumented selections, all eight cards redrew with either build. The Shop also cancels every card's contact state when selection changes. That path toggles the button's disabled state and requests a redraw independently. Shorter setter execution alone saved a median paired 0.03 ms or less of input processing when rounded to hundredths. The first completed frame was slower in four of six pairs on both hosts. The Windows medians differed by 0.007 ms, and the Linux candidate median was 2.496 ms slower. The proposed change does not establish a player-visible improvement.
