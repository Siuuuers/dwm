# Blank Minesweeper cell drawing

Draft #724 is 682f0de0, based on #723 at 9918c017. The original game baseline is 86604a57. The one-line guard avoids drawing a nonexistent mark or number. All backgrounds, borders, brackets and contact indicators follow the same path.

## Reproduction

The Windows Actions workflow installs the official Godot 4.6.3 editor and uses three imported checkouts on one windows-2022 runner. The benchmark branch contains the executable workflow. In the evidence directory windows.yml, windows.ps1, driver.gd, profile.gd and profile-code.py correspond to .github/workflows/windows-smoke.yml, tools/blank_draw.ps1, tools/cell_draw.gd, tools/cell_profile.gd and tools/profile-code.py. windows-report.py extracts all 20 outputs from that workflow's logs ZIP named windows-logs.zip. The normalized raw outputs and report tables are in windows/.

Linux used Godot 4.6.3, Xvfb and Mesa llvmpipe. For a fresh process point XDG_DATA_HOME at an empty directory and DWM_PANEL_TIMING_PATH at a new JSON output. From the imported checkout run the following with a display.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 --script /path/to/driver.gd -- --phase2r-bootstrap-mode=test_manual
```

Each revision runs four times in interleaved order. Prefixes in raw filenames give their run order. For the additional eight profiling processes, apply profile-code.py to a disposable checkout of #723 or #724 and use profile.gd. report.py beside each host's JSON samples rebuilds its CSVs. The scripts check state, geometry, accessibility names, Rules focus, and rendered pixels. Native input is outside the timed region. All comparisons are within one host. These are game viewport frames from the editor and cloud software graphics.

The driver opens a fixed 18×18 scene challenge with 324 blank, covered cells in English at 125%. It measures cold load, construction, binding/configuration/presentation, and time until the first drawn board. After one discarded repaint, it queues all cells for redraw on each of 40 frames. This intentionally stresses full-board drawing. Ordinary gameplay also has frames in which only a subset of cells redraw. CPU instrumentation separately times the actual contents of all 324 draw callbacks, summing microseconds per frame. The ordinary frame benchmarks contain no callback timing probes. Each value in results.csv is the median of four independent process observations. For repaint and draw-script time, each process first takes the median of its 40 frames.

windows-first-board.csv splits the prior release-template run, which included 86604a57 and #723. The row until_draw includes queued work, rendering and frame scheduling after open_panel returns. It does not measure GPU execution in isolation. The separate stage medians need not sum to the median total.

[Earlier Windows release-template data](https://github.com/Siuuuers/dwm/tree/ea1f6989b30622e842bce099883f6374edaf3586/tools/player_latency/evidence/exported-panel)

## Regression scope

The six cell atlas PNGs had identical SHA-256 values on all three revisions. The unchanged atlas test stops on numeral 1 extending outside its aperture at ordinary size and 150%. The evidence collector logs that first failing check for each locale and palette, then continues collecting the other atlases. The same six failures reproduced on the original baseline, #723 and #724. The focused test run is separate and covers the cell, grid and scene panel.

A separate Windows run collected all 12 ordinary timings, then stopped because the profiler used the Windows default text encoding to read localized source code. The replacement reads UTF-8 explicitly. The independent ordinary samples from that earlier runner are in pilot/. They are reported separately.

[Windows timing run](https://github.com/Siuuuers/dwm/actions/runs/47360719486) · [Earlier Windows run](https://github.com/Siuuuers/dwm/actions/runs/47359917212)

## Draw measurements

| Host | Mode | Endpoint | 86604a57 | #723 | #724 |
|---|---|---|---:|---:|---:|
| Linux | ordinary | first_board | 341.447 | 356.63 | 375.397 |
| Linux | ordinary | repaint | 26.258 | 25.707 | 26.221 |
| Linux | instrumented | draw_scripts | unmeasured | 3.534 | 2.649 |
| Windows | ordinary | first_board | 300.115 | 301.863 | 301.034 |
| Windows | ordinary | repaint | 35.977 | 37.607 | 35.031 |
| Windows | instrumented | draw_scripts | unmeasured | 6.49 | 5.897 |

All values are milliseconds. Cross-version save checks passed for completed and lost challenge routes in both directions between 86604a57 and #724. The eight processes executed 976 assertions.
