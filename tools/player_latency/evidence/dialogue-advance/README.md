# Advancing visible Day 1 dialogue

Baseline `86604a57` and caption-button style draft `4e4ba8081b5c4cc05f3f117d21c51eb9f526a457` ran in Godot 4.6.3. Each fresh process started a new game from the production title screen in English and advanced from the first line through Day 1 lines 002–005. The starting line was fully revealed and acknowledged, and the normal input block had cleared. Each process used one input method throughout. Build order alternated between pairs. Windows also alternated input-method order.

The table reports milliseconds to the first post-draw callback with the target line ID, exactly its authored text installed in the visible caption, and at least one character revealed (or all characters visible). The full reveal and next eligible input are separate endpoints. Each process contributes the median of its four transitions; each build is then summarized across four matched Linux process pairs or six Windows process pairs per input method. The CSV lists each line separately, synchronous dispatch, and median paired differences.

| Host | Input | First drawn text, baseline → draft | Faster pairs | Full reveal, baseline → draft | Next input eligible, baseline → draft |
| --- | --- | ---: | ---: | ---: | ---: |
| Linux | Enter | 22.2 → 21.8 | 2/4 | 774.4 → 764.2 | 882.4 → 875.9 |
| Linux | Mouse | 24.1 → 22.8 | 3/4 | 769.5 → 774.3 | 874.3 → 878.3 |
| Windows | Enter | 17.2 → 16.8 | 5/6 | 764.3 → 767.9 | 876.5 → 880.4 |
| Windows | Mouse | 17.3 → 17.3 | 5/6 | 764.3 → 772.1 | 876.7 → 884.6 |

Across the 160 measured advances, the draft changed median input-to-drawn-text latency by 0.0–1.4 ms at the displayed precision. Full reveal and next-input timings moved in both directions. The 120× component result for changing reading-control availability does not extend to ordinary dialogue advancement.

## Equivalence and limits

All four line IDs and complete-text SHA-256 digests matched the authored timeline. Each caption kept keyboard focus. The harness checked the seven reading-control accessibility names, disabled states and focus modes after each transition. Both builds used the default reveal speed. The next-input timer includes the engine’s own input gate and the process-frame granularity of observing it.

Linux used an imported project with Xvfb and Mesa software rendering. Windows used verified release PCKs in the same checksum-pinned Godot runtime on the same runner for each pair. Both used dummy audio. Physical screen scan-out, native speech, controller input and other story passages were outside this measurement.

An initial pilot sent another input after the visual reveal but before the input gate had reopened. Its timeout was excluded. The reported harness waits for the gate and checks the target text at the first-draw endpoint. No production code changed for this follow-up.

Run `python3 report.py` next to the archived logs to validate the run counts, output, revision receipts and timings and regenerate timings.csv.

[Draft PR #731](https://github.com/Siuuuers/dwm/pull/731) · [Windows run](https://github.com/Siuuuers/dwm/actions/runs/47408678054)
