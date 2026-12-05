# First Day 7 challenge opening after restoring a manual save

Baseline 86604a57. The global candidate moves SceneChallengePanel.gd from fourth to second in the optional background queue. The desktop scene remains first. The same resources are requested by the same loader after runtime readiness, and each consumer can still load its resource on demand. The conditional candidate keeps the default queue order. When a live scene has an active challenge, it asks the existing loader to promote the panel. An in-flight request continues to completion.

## Measurements

Godot 4.6.3 standard with the compatibility renderer and dummy audio. Each comparison alternates six baseline and six candidate processes on one machine per platform. Windows Server 2022 uses one GitHub Actions runner per cohort. Linux uses Xvfb with llvmpipe. Timings use engine ticks and the renderer's post-draw event. Each launch uses a private data directory. OS disk caches are left under host management. Compare variants within the same cohort.

- The restored route opens the title drawer, loads a copy of the Day 7 manual slot from fixture 95bb4f87, observes the fully revealed caption at line.Day7.untouched.impulse.004, then opens and closes Check Computer three times. Separate metrics cover pointer dispatch, pointer through next draw, Load through caption, and Load through the first drawn challenge. The latter includes the driver's four process frames before the caret click and the authored reveal timing. It omits the earlier title and drawer navigation. Each process verifies the unstarted challenge, focus, Home label, rendered region, return to the saved caption and unchanged manual slot bytes.
- The profile cohort pairs uninstrumented baseline runs with baseline runs instrumented inside open_scene_computer. The script load, constructor, addition to the scene tree, panel binding and presentation have separate timestamps. These wall-clock intervals include any engine contention. The load cohort traces both queue orders and samples the active resource request, pending queue, cache state and Godot threaded-load status immediately before the first click.
- The priority cohort compares baseline with the one-line queue reorder using uninstrumented game code. The stack cohort makes the same comparison on top of draft #741. In results files, base and trace are the before and after variants for that cohort.
- The fresh cohort clicks New Account on the first available title frame before runtime readiness. It opens Check Computer at the Day 1 caption, enters Contacts, Shop and Minesweeper, returns Home after each, and closes, reopens and closes the desktop. Accessible launcher names, button states, focus and app state must match, and the opening caption must resume. This checks the desktop app scripts that now sit later in the queue. Other inputs, locales and physical displays have separate coverage.
- The selective and select-fresh cohorts repeat the restored and fresh routes against the conditional candidate.
- Additional regression checks use the existing application bootstrap and title lifetime suites. Separate restored Day 7 runs compare English and Japanese/English caption hashes, four Save drawer images, focus, accessible controls and original manual slot bytes.

To reproduce, point HISTORY_GAME at a disposable imported checkout containing the recorded Git revisions. Set GODOT_BIN and XVFB_BIN, and point HISTORY_FIXTURE at tests/manual/issuer-title-profile from 95bb4f87. Use Bash to run verify.sh in each cohort directory (the profile is at the top level). Run check-tests.sh and check-save.sh for the additional checks. The Windows directories record the exact diagnostic commits and workflow runs. Run report.py and restore-check/check.py to validate logs and regenerate the CSVs. Each summary row gives the minimum, median and maximum of six independent processes.

## Results

Each cell shows baseline → candidate, in median milliseconds. The conditional version keeps the original queue and promotes the panel only when a live scene session has an active challenge reference. Its baseline is 86604a57. The #741 row uses cef8e4fd as its baseline.

| Candidate | Player action | Windows | Linux |
|---|---|---:|---:|
| Global reorder | Day 7 first challenge draw | 139.1 → 68.9 | 154.2 → 82.6 |
| Global reorder | Day 7 Load through challenge draw | 394.8 → 324.8 | 576.9 → 471.5 |
| Global reorder on #741 | Day 7 first challenge draw | 140.8 → 68.1 | 140.6 → 79.1 |
| Global reorder | Day 1 first desktop draw | 108.2 → 163.4 | 116.8 → 199.9 |
| Global reorder | Day 1 first Contacts draw | 208.1 → 149.2 | 308.8 → 246.1 |
| Conditional priority | Day 7 first challenge draw | 121.1 → 76.6 | 122.4 → 79.6 |
| Conditional priority | Day 7 Load through challenge draw | 379.6 → 324.8 | 497.6 → 477.9 |
| Conditional priority | Day 1 New Account through caption | 2805.6 → 2839.4 | 2358.9 → 2531.4 |
| Conditional priority | Day 1 first desktop draw | 137.7 → 135.9 | 114.9 → 112.6 |
| Conditional priority | Day 1 first Contacts draw | 253.8 → 251.9 | 262.7 → 289.6 |
| Conditional priority | Day 1 first Shop draw | 154.5 → 154.4 | 184.1 → 184.8 |
| Conditional priority | Day 1 first Minesweeper draw | 147.7 → 147.5 | 139.9 → 137.2 |

Raw samples and min/median/max for every measured interval are in samples.csv and summary.csv. The loader-state files record cache and queue observations. The action timings describe these specific cloud workloads. They do not measure frame rate, physical GPU performance or game-wide speedup.
