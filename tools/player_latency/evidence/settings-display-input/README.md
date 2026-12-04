# Selecting a display mode in Settings

These cloud benchmarks exercise the Settings Display category in Godot 4.6.3 standard. Each trial opens a real OptionButton popup. The keyboard route starts with the option focused, opens with Space, moves through the menu with Down and confirms with Enter. The pointer route focuses the option in setup, clicks the control and selects a popup row through the root viewport. The probes send Godot input events. They exclude physical device latency and the time spent opening or navigating the popup. Both measure from the confirming key or mouse press through the release and the first drawn frame at the selected output geometry with the popup closed. Dispatch is the duration of the confirming press and release. Geometry and profile checks after dispatch can add slight instrumentation overhead to the frame interval.

The original baseline is 86604a57b7b52f82a42046539766ea36ff4fe3f6. The comparison build is 69d62fdd16294780bf0bb49c33c71584ab930233. Its Settings changes index preference records by path (draft 671) and avoid reapplying unchanged control styles during routine refresh (draft 672). Other commits in its ancestry affect Minesweeper verification and a board test, which this fixture does not call. This benchmark contributes measurements of existing changes.

Every trial mounts an 800×656 rendered Settings surface with the real profile, localization, input, audio-settings transactions and window manager. Storage is memory-backed and audio playback is modeled. A new profile owner reloads the final preferences from the same storage. The test checks selected values, one profile revision per confirmation, output mode/size, popup closure and focus. The native output port also restores the entering window state at the end of each process.

The Windows series use a single Windows Server 2022 runner per input method, changing the Godot main window through the production Windows port. At borderless selection the timer ends at the first drawn changed root size. At windowed selection it ends at the fitted root size. Each borderless sample then checks the client bounds against the work area using a separate Win32 query outside the timer. The built-in supported-size filter controls which explicit size choices can run. Linux uses Xvfb and Mesa llvmpipe to draw the same presentation with a modeled output port that exposes 1280×720 and 1600×900. Linux measurements include application handling and drawing only. Physical screen scanout, durable disk writes, screen-reader speech and multi-monitor configurations remain unmeasured.

Within each series, four fresh processes per revision run in balanced order. Each process performs two cycles. The table reports the median of four process medians for each action and revision. Raw samples include dispatch and frame times, both engine and output sizes, number of frames and cycle number. Compare builds within each input method and platform. The Windows keyboard and pointer series ran on separate hosted instances.

To reproduce, use the windows.yml next to the matching driver and copy its probe.gd to tests/manual/probe_window_input.gd. The Windows workflows import each revision, use a fresh test storage root per launch and filter GUT to test_confirm_display_option. The Linux run.sh files retain the binary and worktree paths used in the cloud and expect Xvfb. Adapt those paths and provide each trial label as a separate argument. Run python3 report.py with the raw trial directories beside it to regenerate samples.csv and medians.csv.

[Windows keyboard run](https://github.com/Siuuuers/dwm/actions/runs/47331060057) · [Windows pointer run](https://github.com/Siuuuers/dwm/actions/runs/47331446784)

## Median time to first drawn geometry

| Host and input | Selection | Baseline | Drafts 671 and 672 | Speedup |
|---|---|---:|---:|---:|
| Windows keyboard | borderless | 92.1 ms | 56.0 ms | 1.64× |
| Windows keyboard | windowed | 91.5 ms | 51.0 ms | 1.80× |
| Windows pointer | borderless | 100.5 ms | 61.3 ms | 1.64× |
| Windows pointer | windowed | 94.3 ms | 56.5 ms | 1.67× |
| Linux keyboard (modeled output) | 1280x720 | 85.3 ms | 30.9 ms | 2.76× |
| Linux keyboard (modeled output) | 1600x900 | 84.9 ms | 36.0 ms | 2.36× |
| Linux keyboard (modeled output) | borderless | 93.1 ms | 33.4 ms | 2.79× |
| Linux keyboard (modeled output) | windowed | 78.7 ms | 34.4 ms | 2.29× |
| Linux pointer (modeled output) | 1280x720 | 78.0 ms | 32.6 ms | 2.40× |
| Linux pointer (modeled output) | 1600x900 | 79.4 ms | 31.8 ms | 2.50× |
| Linux pointer (modeled output) | borderless | 80.0 ms | 34.1 ms | 2.35× |
| Linux pointer (modeled output) | windowed | 82.5 ms | 33.2 ms | 2.48× |

On both Windows runners, the work area was 1024×728. No larger resolution presets were available. Linux tested explicit sizes through modeled output.
Pointer focus after confirmation in windows-mouse was ['none'] on the baseline and ['none'] on the comparison build.
Pointer focus after confirmation in mouse was ['none'] on the baseline and ['none'] on the comparison build.

The window manager, native port contract and Settings window integration suites passed 36 tests and 450 assertions on each revision. The checks cover failed output application, restoration, disabled controls, profile revisions and preference publication.
