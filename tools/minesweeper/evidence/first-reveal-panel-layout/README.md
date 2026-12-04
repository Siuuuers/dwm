# Layout measurement on the first Minesweeper reveal

The probe opens the desktop at the restored Day 1 caption line.Day1.011 and presses cell zero on its 8×8 board. Each timed launch copies the same manual save, uses Godot 4.6.3 and measures the button press through frame_post_draw. A separate Windows Server 2022 workflow and a Linux Xvfb/llvmpipe runner each ran six pairs, alternating the order. Compare revisions within each machine. Frame completion excludes physical display and scanout.

Separate Linux runs recorded ten stages inside MinesweeperPanel.present. The largest median stage on the original was _measure. A register update could cause all three layout probes to be built again. The candidate still measures and validates changed register facts. When its actual height, the panel settings, and the assignment values all match the preceding successful measurement, the previous dock and assignment-sheet geometry can be reused. Changed inputs that affect either control go through the existing full measurement. This experiment is a standalone change against 86604a57. The combined timings in the instrumented report refer to #717 and #735 together, without this change. Draft #718 also edits _measure for foresight-only changes and would need integration testing if combined.

summary.txt contains player timings, paired wins, per-stage microseconds and verified digests. The separately instrumented stages include clock-read overhead. The last stage includes synchronous signal listeners. Two independent rendered probes hash the full visible panel before and after the action. The focused suites exercise supported presentation tuples and retained focus. The connected integration checks create a reveal save on each version and load it on the other. Native speech latency, physical GPU presentation and other board actions were outside this experiment.

## Repeat the measurements

Use a disposable imported checkout on a named branch. Fetch the evidence branch and its parents. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN to absolute paths. Put the absolute path to the fixture directory in fixture.path beside this README. The fixture is available at 41e752fba01fe92c2c30c56f135711706d7606ea under tools/minesweeper/evidence/deterministic-sampling/rendered/windows/fixture. Run bash trials.sh, bash compare.sh, bash pixels/trials.sh, bash check.sh and bash connected.sh sequentially. The two GUT scripts use the checkout's .godot/phase2r_tests scratch directory. The Windows workflow's revision and job logs are under windows/. Run python3 report.py to compare collected measurements.
An additional cold-versus-retained comparison passed all 160 cases spanning five locales, two font styles, two scale settings, two target sizes and four mine estimates. Run bash cold.sh to repeat it. GUT reported orphan-node warnings in both original and candidate panel/register suite runs.

| Median | Linux original | Linux candidate | Windows original | Windows candidate |
|---|---:|---:|---:|---:|
| Input dispatch | 10.73 ms | 8.47 ms | 16.69 ms | 13.25 ms |
| First drawn frame | 34.32 ms | 30.12 ms | 32.08 ms | 32.11 ms |

Dispatch improved in all six pairs on each platform. The drawn frame improved in five Linux pairs and one Windows pair. Windows did not show a repeatable improvement in the visible action.
