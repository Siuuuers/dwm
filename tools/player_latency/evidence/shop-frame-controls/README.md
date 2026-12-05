# Day 1 Shop selection, repeat-click and idle frames

All measurements use gameplay from 86604a57. From New Account on the first story line in English, each process opens Computer, visits Contacts, returns Home, and opens Shop. An initial click selects and focuses the first card. Two circuits visit all eight cards. Each step includes three conditions: move the pointer and click the next card, click the currently selected card, and wait for a frame without input. Each process uses one of the six possible orders. This gives every condition the same distribution of item identities, with 16 observations per condition per process. Every action begins just after a completed settling frame. Clicks use the same pointer motion and press/release sequence. These timings measure injected pointer input to engine draw completion, not physical device or monitor latency.

The study used six fresh processes on one cloud host per platform, Godot 4.6.3 compatibility rendering and dummy audio. Linux used Xvfb and llvmpipe. Windows used the same baseline release PCK on one windows-2022 runner. There is no change to gameplay code in either timing build. The Linux method tracing runs are separate.

## Timings

The entries are medians of six process medians. The paired file subtracts control from change within each process before taking the median.

| Platform | Interval | Different card (ms) | Same card (ms) | Idle (ms) |
|---|---|---:|---:|---:|
| linux | dispatch | 1.306 | 0.664 | 0.002 |
| linux | draw | 27.258 | 26.235 | 25.802 |
| windows | dispatch | 1.701 | 0.988 | 0.002 |
| windows | draw | 32.019 | 32.005 | 31.993 |

An idle dispatch value records only the driver clock and branch. Idle frame time includes frame pacing, scene processing and rendering. These measurements cannot separate those costs or establish a hardware limit. In all 576 timed observations the driver verified the selected item, text, quantity, price, buy accessibility label, focus and scroll against the previous baseline recording. All sessions returned Home and closed the Computer on the original Day 1 line.

## Separate Linux method traces

An instrumented copy of ShopApp recorded nine methods during six further baseline sessions, with the same actions and orders. For each selection the measurement accumulates inclusive GDScript time across every call to a method, including callbacks deferred until the first completed draw. Calls can nest. Adding times across methods would double-count work.

| Method on a change of selection | Median calls | Median inclusive time (µs) |
|---|---:|---:|
| _select_item | 4.0 | 620.25 |
| _render_selection | 1.0 | 541.5 |
| _provider_can_purchase | 1.0 | 249.0 |
| _wire_focus | 2.0 | 168.25 |
| _measure_information | 1.0 | 103.75 |
| _refresh_balances | 1.0 | 52.75 |
| _verify_dock_fit | 1.0 | 37.0 |
| _draw_plate | 1.0 | 20.5 |
| _cancel_contacts | 1.0 | 18.0 |

## Reproduction

Use an isolated imported baseline project. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN and run measure.sh. For the optional method tracing use a disposable copy of the project and run phases/measure.sh. The Windows folder contains the release workflow and driver. analyze.py checks the action and route states and generates samples.csv, paired.csv, summary.csv and phases.csv from the retained logs.

[Windows job](https://github.com/Siuuuers/dwm/actions/runs/47463971139)

## Interpretation

In each of six processes per host, changing the selected item took more synchronous input time than clicking the already-selected card. The paired median difference was 0.622 ms on Linux and 0.713 ms on Windows. On Windows the next completed frame was near 32 ms for all three conditions. On Linux, changing selection took 1.337 ms more to draw than idle on the paired median, with four of six processes slower. These are baseline measurements on the cloud hosts. They do not predict how much of the frame interval could be removed on a player's device.

Of the traced Linux methods, purchase eligibility accounted for 249 µs per change and the two keyboard focus wiring calls accounted for 168 µs inclusive in total. The selected-item handler including its nested work took 620 µs. These are candidates for further profiling where the same work occurs on longer player actions. Nothing in this study changes frame pacing, game behavior or saves.
