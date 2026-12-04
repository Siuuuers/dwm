# Minesweeper layout reuse across foresight updates

Draft PR 718 at e2ec2616 builds on PR 717 at 82d3bd2a. The original baseline is 86604a57. Each reveal publishes the current foresight score. The desktop register displays rounds and mine estimate, while the assignments sheet uses the published claims. The layout cache now keeps the same geometry when foresight alone changes. The panel validates the entire register on each lookup and continues to install the current score on the live register.

## Rendered player actions

Each fresh process opens the real game, clears two Intermediate boards and saves. An identical starting issuer document makes all 120 chosen cells reproducible. The timing driver measures pointer press and release independently, from event dispatch to its return and to the first subsequent Godot draw. Reveals execute on press. The driver preserves the original fixture’s frame waits. It records full public panel projections, focused cell, accessible names and contact states after each settled click. It also records pixel hashes from sampled viewport rectangles. Input sequences and mine layouts match across platforms. Public states and pixels are compared to the same-host reference.

Godot 4.6.3 standard uses its compatibility renderer on both platforms. Linux ran four fresh processes per revision in interleaved order on one Xvfb/Mesa llvmpipe host. Windows ran two per revision in one Windows 2022 cloud job. Each process contributes its own median and nearest-rank 95th percentile. medians.csv and p95.csv take the median of those process statistics. samples.csv includes every event, and processes.csv includes each process maximum. These measurements exclude physical input delivery, monitor scan-out, native speech and the time a person takes to choose a cell.

## Panel costs

Separate, instrumented Linux runs recorded consecutive panel presentation stages. panel-stages.csv includes every observed presentation, including startup and settlement. The measure-and-configure column times the interval from successful panel validation through the layout lookup and any required widget configuration. Cell-validation time spans both panel validation and worksheet installation, so it overlaps those stage times.

For the direct layout replay, a separate original #717 run captured the ordered inputs and expected geometry of each layout lookup across both complete rounds. Each record in replay/sequence.txt is a pair of hex-encoded Godot variants, generated via var_to_bytes to preserve integers, string names and vectors. A fresh panel replays the entire sequence in order and checks every resulting geometry dictionary against the recorded value. The probe times the layout method alone, including cache misses. File reading, variant decoding, correctness checks, rendering and input handling are outside the timed calls. Four fresh processes per revision run in interleaved order. layout-medians.csv reports the typical call and the total time for the full sequence. These numbers have narrower scope than the rendered press-to-frame measurements.

## Regression checks

focused.log covers the rendered cell, grid, worksheet, panel and worksheet layout suites. The new test submits 0, 12 and null foresight, checks that each value reaches the register and that the measurement object is reused. It then rejects a negative integer, a float and a string. The test suite also exercises changed round counts, assignments, languages, text sizes, palette, color presets, contrast and large target sizes.

Separate save checks play two ordinary rounds, save, reopen the settled game in a new process and make the eligible Supportz purchase. Both original-to-combined and combined-to-original directions are covered. For those checks the combined tree adds the panel and cell changes from this draft’s stack to the solver stack in 6cbccdfb. The ordinary click workload bypasses the no-guess solver.

## Reproduce

Use disposable, imported checkouts of the three revisions. Apply measure/instrument.py from each game root, then use a fresh XDG_DATA_HOME on Linux or APPDATA on Windows for every launch. Copy measure/desktop-issuer-root.json to godot/app_userdata/DWM under this data root. Set DWM_TEST_ROOT to a new directory below the checkout’s .godot/phase2r_tests. Ensure .godot/ci exists and use a 1920×1080 X display on Linux. Run the following command from the game root.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/integration/test_scene_same_day_supportz_create.gd -gexit -glog=1
```

Use the launch orders and filenames in report.py. The Windows workflow, including checksum verification of the engine archive, is in windows.yml. Windows Actions run 47342688863 contains its original output. Use trace/instrument.py on fresh source checkouts for the separate panel stage trace. For the direct replay copy replay/probe.gd into tests/manual in a clean checkout, set DWM_LAYOUT_SEQUENCE to the absolute path of replay/sequence.txt, and run Godot with `--headless --script res://tests/manual/probe.gd`. Run analyze-layout.py beside the evidence folders to regenerate the panel and replay tables.

Of 132 recorded layout lookups, 118 changed only foresight, 11 changed another input, two repeated the entire input and one initialized the cache. For foresight-only updates, the baseline median was 3,657.5 µs and PR 718 took 9.5 µs. The complete 132-call sequence, including the cold call and other layout changes, fell from 595.6 to 109.1 ms. Fully identical inputs were already cache hits and increased from 10.25 to 31.75 µs in this two-call subgroup. Windows release dispatch also rose from 0.98 to 1.03 ms, even as release-to-frame time improved. The focused suites emitted the same orphan-control warning counts as the parent’s previously recorded suites.
