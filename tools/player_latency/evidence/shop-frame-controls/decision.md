
## Interpretation

In each of six processes per host, changing the selected item took more synchronous input time than clicking the already-selected card. The paired median difference was 0.622 ms on Linux and 0.713 ms on Windows. On Windows the next completed frame was near 32 ms for all three conditions. On Linux, changing selection took 1.337 ms more to draw than idle on the paired median, with four of six processes slower. These are baseline measurements on the cloud hosts. They do not predict how much of the frame interval could be removed on a player's device.

Of the traced Linux methods, purchase eligibility accounted for 249 µs per change and the two keyboard focus wiring calls accounted for 168 µs inclusive in total. The selected-item handler including its nested work took 620 µs. These are candidates for further profiling where the same work occurs on longer player actions. Nothing in this study changes frame pacing, game behavior or saves.
