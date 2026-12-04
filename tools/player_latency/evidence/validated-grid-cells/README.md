# Minesweeper cell validation during a reveal

The grid validates every public cell and its actions during panel presentation. Each cell previously repeated the same checks while installing the board. This draft reuses the result for the exact projection when its dictionary, cell array, cell dictionaries and action arrays were all read-only at validation time. The grid consumes the result once. Direct cell presentations still validate normally.

Mutable submissions are checked again at presentation, including those with read-only outer containers and editable action arrays. A regression test edits and then freezes an action array after the initial check and verifies that the grid refuses it without replacing the board. A second test exercises the fully frozen path and its accessible flag label.

Baseline 86604a57, parent e2ec2616 (#718), draft d63591db4ddcced1c6bf83683ba493b22cc5bf1c (#719).

## Rendered player actions

Each fresh process opens the real game, clears two Intermediate boards and saves. An identical starting issuer document makes all 120 chosen cells reproducible. The timing driver measures pointer press and release independently, from event dispatch to its return and to the first subsequent Godot draw. Reveals execute on press. The driver preserves the original fixture’s frame waits. It records full public panel projections, focused cell, accessible names and contact states after each settled click. It also records pixel hashes from sampled viewport rectangles. Input sequences and mine layouts match across platforms. Public states and pixels are compared to the same-host reference.

Godot 4.6.3 standard uses its compatibility renderer on both platforms. Linux ran four fresh processes per revision in interleaved order on one Xvfb/Mesa llvmpipe host. Windows ran two per revision in one Windows 2022 cloud job. Each process contributes its own median and nearest-rank 95th percentile. medians.csv and p95.csv take the median of those process statistics. samples.csv includes every event, and processes.csv includes each process maximum. These measurements exclude physical input delivery, monitor scan-out, native speech and the time a person takes to choose a cell.

## Panel costs

Separate, instrumented Linux runs recorded consecutive panel presentation stages. panel-stages.csv includes every observed presentation, including startup and settlement. The measure-and-configure column times the interval from successful panel validation through the layout lookup and any required widget configuration. Cell-validation time spans both panel validation and worksheet installation, so it overlaps those stage times.

The separate Linux headless grid probe installs a 16×16 board and then flags 32 cells, one per update, via can_present followed by present. Each installed board and the newly flagged cell’s accessible name are checked after timing. Four fresh processes per revision exercise fully mutable, shallow-frozen and fully frozen inputs. Projection construction, initial configuration, verification and rendering are outside these measurements. The probe uses prebuilt public board shapes and does not time game logic.

## Regression checks

focused.log covers the cell, grid, worksheet, panel and worksheet layout suites. Separate save checks play two ordinary rounds, save, reopen the settled game in a new process and make the eligible Supportz purchase. Both original-to-combined and combined-to-original directions are covered. For those checks the combined tree adds the grid, panel and cell changes from #719 to the solver stack in 6cbccdfb. The ordinary click workload bypasses the no-guess solver. The combined local commit is 06d7898e4c305fd4714a74435e8e969e04ac1167.

## Reproduce

Use disposable, imported checkouts of the three revisions. Apply measure/instrument.py from each game root, then use a fresh XDG_DATA_HOME on Linux or APPDATA on Windows for every launch. Copy measure/desktop-issuer-root.json to godot/app_userdata/DWM under this data root. Set DWM_TEST_ROOT to a new directory below the checkout’s .godot/phase2r_tests. Ensure .godot/ci exists and use a 1920×1080 X display on Linux. Run the following command from the game root.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/integration/test_scene_same_day_supportz_create.gd -gexit -glog=1
```

Use the launch orders and filenames in report.py. The Windows workflow, including checksum verification of the engine archive, is in windows.yml. Windows Actions run 47344979143 contains its original output. Use trace/instrument.py on fresh source checkouts for the separate panel stage trace. For the headless grid probe, copy control/probe.gd to tests/manual/probe.gd in the imported checkout and invoke Godot with --headless --script res://tests/manual/probe.gd. Use the same Linux launch order as the rendered runs. Use report.py, trace-summary.py and control-summary.py to regenerate the CSV files.

Mutable input has a production caller. DatingPhysicalOwner builds the pre-start scene challenge board using ordinary writable containers, and SceneChallengePanel validates its grid before presenting the worksheet. The synthetic flag control measures this form of input. The elapsed time for a whole scene challenge remains unmeasured here.

## Observed results

Linux release-to-draw took 39.012, 30.282 and 31.588 ms for the original, #718 and #719 respectively. Linux press-to-draw took 61.537, 47.382 and 46.836 ms for the original, #718 and #719 respectively. Windows release-to-draw took 48.645, 26.261 and 26.79 ms for the original, #718 and #719 respectively. Windows press-to-draw took 69.07, 41.059 and 39.965 ms for the original, #718 and #719 respectively. 

Linux release-to-draw p95 was 60.679, 54.836 and 52.247 ms respectively. Linux press-to-draw p95 was 105.131, 91.196 and 72.694 ms respectively. Windows release-to-draw p95 was 51.34, 29.585 and 31.061 ms respectively. Windows press-to-draw p95 was 73.188, 44.812 and 43.345 ms respectively. 

The separate trace counted 512 and 256 cell validations at the median presentation in #718 and #719, taking 3.523 and 1.775 ms respectively. For mutable boards, the direct grid control took 6.015, 6.917, 8.584 ms respectively across the original, #718 and #719. For shallow boards, the direct grid control took 6.581, 6.227, 8.009 ms respectively across the original, #718 and #719. For frozen boards, the direct grid control took 6.311, 6.022, 4.241 ms respectively across the original, #718 and #719. The focused suites reported the same orphan-control warning counts as #718. Native speech was unavailable in the Linux environment.

Within each revision, process medians for press to next draw spanned the following ranges in milliseconds.

| Platform | Original | #718 | #719 |
|---|---:|---:|---:|
| Linux | 60.36–62.68 | 43.30–51.33 | 45.34–49.78 |
| Windows | 68.93–69.21 | 40.63–41.49 | 39.66–40.27 |
