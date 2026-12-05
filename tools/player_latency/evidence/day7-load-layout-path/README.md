# Day 7 Load to first drawn caption

This benchmark follows a manual Day 7 slot from the title screen to the first drawn frame after the caption admits history. The game baseline is 86604a57 and the save fixture is from commit 10b9f55d1465fa0c0a45daa562a4875987f49d1e, directory tests/manual/issuer-title-profile. Godot 4.6.3 runs with the Compatibility renderer and Dummy audio. Linux uses a rendered Xvfb session with Mesa software rendering. Windows loads each separately exported Windows release pack with the checksum-pinned console engine. All paired comparisons use the same host within one job. Different jobs and platforms have different absolute timings.

## What the drivers measure

Each fresh process gets its own copy of the fixture. The driver opens the drawer, selects the first manual slot, clicks Load, and waits for the caption and frame. Every run checks the original manual slot bytes. The report checks the expected line ID. The linked-scene experiment also compares the active base scene and three layer paths. The engine's timestamps give elapsed wall time, including rendering and frame scheduling. The interval between two signals can include callbacks, validation, and other synchronous work. Individual phase medians from separate runs must not be added.

The first Windows workflow and six instrumented Linux runs separate activation, publication, input dispatch, and the final frame. The detail drivers instrument the narrative bridge. The Linux nodes driver narrows the intervals to loading the default base scene and individual textures. Each code overlay is diagnostic and exists only in the disposable benchmark checkout. A few baseline shutdowns report an ObjectDB leak warning. The timed action and save verification completed. These runs do not establish the cause of the warning or validate physical audio and screen-reader output.

## Two candidate changes

The path candidate returns the installed default layout scene path directly when a style needs a path string. The existing base-scene loader uses the same path getter. Cold lookup and instantiation are timed separately in the attribution run.

The linked candidate gives the shipped caption style an explicit reference to the same default PackedScene. The ordinary plugin path-resolution code stays in place. Its driver records engine elapsed time at runtime readiness, the drawn ready title, the click, and the caption, plus Godot static memory usage at the caption. This memory counter excludes GPU memory and OS process overhead. The reported title metric follows full runtime readiness and may occur after the first interactive title frame.

Each Windows comparison uses 12 matched fresh-process pairs, with reversed order. The two candidate Linux comparisons use eight alternating pairs. The Linux attribution comparison uses five. For paired deltas, positive means the candidate used less time. The test suites cover caption style refusal, dating caption presentation and controls, and reading restore admission. The parity script checks default, inherited, explicit, and missing layer information, detached overrides, and actual instantiation.

## Replay

Run report.py, detail-report.py, path/compare.py --verify, and linked/report.py --verify with Python 3 from the archived evidence directory. The stored GitHub run receipts identify the exact Windows workflow, exported package hashes, and fixture for each experiment. The Linux scripts use this cloud workspace's checkout and tool discovery paths. Replaying elsewhere requires an imported disposable baseline checkout, its Godot 4.6.3 executable and Xvfb, plus the matching save fixture. Each measurement script restores the baseline after it runs. The samples CSV and summary text retain milliseconds and sample counts.

The first Windows run of the linked candidate exported identical pack hashes. Its timings were excluded. The replacement workflow builds each version with a separate Godot import cache and checks the explicit scene reference inside the running pack. The final Linux linked comparison also checks the live reference on every trial. The older Windows receipt and package hashes are retained to document the exclusion.

The separate Linux confirmation trace times mounting the layout into the scene tree after restoring the reading frontier. The reported overlap is time inside add_child during that interval, including callbacks. This does not measure the GPU's rendering time. The three validation calls in that interval are timed separately.

## Decision

Keep both default-layout experiments off the production branch. Returning the path directly sped up that individual lookup (75.307 to 0.027 ms median on Linux), but the next scene load took 83.314 ms versus 0.194 ms. Windows Load to drawn caption was faster in 6/12 pairs. Explicitly linking the scene to the shipped style also gave no repeatable restore improvement (Windows 246.74 to 246.97 ms, faster in 5/12 pairs; Linux faster in 4/8). All runs restored the expected Day 7 caption and preserved the manual slot. The first identical-pack Windows job was excluded and repeated with independently imported packs and live reference checks. Each candidate passed 39 focused tests and 880 assertions. A separate Linux trace recorded a median 74.02 ms mounting the layout during the 92.42 ms interval between restoring the reading frontier and publishing the narrative. Restore validations consumed 1.53 ms there. On Windows the corresponding full interval was 75.33 ms; its mounting share remains unmeasured.
