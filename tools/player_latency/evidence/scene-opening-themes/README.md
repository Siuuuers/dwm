# Opening the scene challenge computer

Opening the 18×18 scene challenge requests 327 Minesweeper themes during the initial refresh, mostly with identical settings. The builder now keeps one private theme and its context. Matching requests return fresh Theme resources populated using Godot’s native merge. A changed context builds a new template. Desktop days are validated before lookup.

The regression test changes a returned theme’s font, size and color, then verifies that subsequent builds retain the authored values. Initial opening benchmarks compare the original and #722 with this draft on the same cloud runners, check the 324-cell public board, accessibility and panel pixels, and measure the button release through the next drawn frame.

The earlier 49.26 ms Linux first refresh on #722 was not reproduced. Four fresh diagnostic launches per revision gave medians of 24.675 ms at 86604a57, 31.962 ms at #721 and 28.471 ms at #722. The actual board opens on release of the Check Computer button. Measuring only the first panel refresh excludes most of the wait.

## Opening measurements

Each value is the median of four fresh launches per build on one host, in milliseconds. These are separate cohorts from the diagnostic launches.

| Platform | Endpoint | Original | #722 | #723 |
|---|---|---:|---:|---:|
| Linux | Theme construction within first refresh | 7.977 | 7.655 | 2.966 |
| Linux | First panel refresh | 29.14 | 32.1 | 26.802 |
| Linux | Second panel refresh | 8.042 | 7.652 | 9.021 |
| Linux | Release to dispatch return | 207.599 | 225.447 | 200.16 |
| Linux | Release to next engine draw | 283.284 | 312.2 | 290.332 |
| Windows | Theme construction within first refresh | 6.042 | 6.062 | 2.397 |
| Windows | First panel refresh | 23.416 | 25.346 | 21.622 |
| Windows | Second panel refresh | 6.551 | 6.571 | 6.509 |
| Windows | Release to dispatch return | 180.531 | 179.014 | 179.512 |
| Windows | Release to next engine draw | 226.254 | 225.953 | 223.869 |

Release-to-draw medians improved against #722 on both hosts. Against the original, the Windows median was 2.39 ms shorter and the Linux median was 7.05 ms longer. There are four observations per revision per host. Ranges for the full opening overlap.

## Theme construction

The separate headless Linux replay builds all 3,840 combinations of five locales, three text scales, two font styles, two palettes, both contrast settings and four color presets, across scene presentation and seven desktop days. It immediately repeats each combination after mutating the returned theme. All original font resource paths, font sizes and every authored color must match the original baseline digest. Each repeated result must be a separate instance, retaining the expected font, size and colors. Each process also builds 324 consecutive scene themes in one configuration. The replay excludes verification from the timed intervals.

| Operation | Revision | Median call (µs) | Whole sequence (ms) |
|---|---|---:|---:|
| Changed configuration (3,840 calls) | 86604a57 | 21.0 | 677.087 |
| Immediate repeat (3,840 calls) | 86604a57 | 22.0 | 114.512 |
| Same configuration (324 calls) | 86604a57 | 15.0 | 5.78 |
| Changed configuration (3,840 calls) | #722 | 20.0 | 676.586 |
| Immediate repeat (3,840 calls) | #722 | 22.0 | 120.639 |
| Same configuration (324 calls) | #722 | 15.0 | 5.759 |
| Changed configuration (3,840 calls) | #723 | 31.0 | 810.672 |
| Immediate repeat (3,840 calls) | #723 | 7.0 | 34.246 |
| Same configuration (324 calls) | #723 | 5.0 | 1.943 |

Changing the configuration every call raised median construction from 20 to 31 µs versus #722. An immediate repeat fell from 22 to 7 µs. For the realistic run of 324 identically configured cells, total construction fell from 5.759 to 1.943 ms.

## Remaining opening costs

The bootstrap trace times the stages of the real button handler. Each trace below is one fresh Linux run, separate from the repeated measurements. The load interval measures synchronous loading of SceneChallengePanel.gd and its dependencies from an imported source checkout. The construction interval covers the initial node tree. Production export timing for these stages remains unmeasured.

| Revision | Panel script load (ms) | Instantiate panel (ms) |
|---|---:|---:|
| #722 | 140.049 | 1.171 |
| #723 | 159.927 | 1.655 |

A separate, intrusive dependency probe loads scripts individually and retains each to show which resources have to be loaded on this path. These isolated intervals have different loading order and must not be added to production times.

## Method and regression checks

Godot 4.6.3 standard, compatibility renderer. Linux uses Xvfb and Mesa software rendering. Windows uses Windows Server 2022. Each trial opens the same scene in a new process using the same issuer document, enables the authored Auto preference and clicks Check Computer in the viewport. The assertions verify that the panel is visible, all 324 cells are installed, captions are held and opening has not started a board. After the click, the driver hashes the public panel, grid focus and accessible name, individual cells, node positions and sizes, focus and pressed states, and the pixels within the visible panel. Each trial must match its same-platform reference. Results include the fresh process ranges in results.csv. The surface clock stops on Godot’s next draw. OS input delivery, monitor scan-out and assistive speech remain outside the measurement. Theme calls are instrumented equally on every revision. No benchmark changes are in the game-code PR.

The focused UI suites passed 129 tests with 16996 assertions. The logs retain the reported orphan-control warnings. Separate rendered scenes create and reopen winning and losing saves in both baseline-to-draft and draft-to-baseline directions. The Linux replay uses three fresh processes per revision.

## Reproduce

Baseline 86604a57, parent 6a2e4bf, draft 9918c017304fb7726d2a3db877d1e50331bd5fc9. Use disposable imported checkouts. From the game root, run instrument.py for the standard opening comparison or trace/instrument.py for the separate stage trace. Configure a fresh XDG_DATA_HOME or APPDATA, copy issuer.json into godot/app_userdata/DWM/desktop-issuer-root.json under that directory (Godot/app_userdata on Windows), create .godot/ci, and set DWM_TEST_ROOT to a new directory below .godot/phase2r_tests. On Linux, use a 1920×1080 X display. Run Godot with the following arguments.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/integration/test_scene_completion_create.gd -gexit -glog=1
```

For the headless replay, copy replay/probe.gd into tests/manual in an unmodified checkout and use --headless --script res://tests/manual/probe.gd. Run report.py and replay/report.py alongside the logs to regenerate the tables. [Windows benchmark run](https://github.com/Siuuuers/dwm/actions/runs/47354141954)
