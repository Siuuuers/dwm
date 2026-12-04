# Combined Minesweeper layout measurements

The four-way first-reveal benchmark compares the original 86604a57, #718 (including its earlier cell-rendering work), #736 alone, and both with one integration correction. The labels in the logs are base, foresight, head and combined respectively. All four run on Godot 4.6.3 against the same copied Day 1 save. Each platform alternates the order in four paired blocks. Linux uses Xvfb and software OpenGL. Windows uses the same Windows Server 2022 runner for its four variants. The timers cover input dispatch and input through Godot's frame_post_draw signal, excluding physical display scanout.

An automatic merge preserves two different formats for the panel's saved layout key. After a same-height register update the saved facts unexpectedly include foresight, although subsequent lookups omit it. The two panel tests added at the same location require a textual merge. Keeping both tests exposed the incorrect key on the combined code. The unfixed revision here keeps both tests and the automatic production merge. The corrected combined revision uses the same normalized key format on each successful path. See check-unfixed.log for the failing identity assertion and check-combined.log for the same suites after the correction. The corrected checkout passed the 160-case retained-versus-fresh geometry check. GUT orphan-node warnings also occur in the standalone baseline run recorded for #736.

The follow-up Linux runs reach the same saved board, reveal the first cell, switch mode with the F key and click the neighboring cell twice. The logs include action, revision, board digest, public mark, mine estimate, accessible cell name, focus and remaining round checks. Separate direct layout calls then use the live panel's settings and a copy of its latest public view. Two loops of 80 calls exercise repeated identical facts and alternating valid foresight scores. Timers exclude preparing the input copies and checking the output. These direct-call timings quantify the cache behavior only. The original manual slot is compared byte-for-byte after every launch.

## Reproduction

Use a disposable named-branch checkout with Godot 4.6.3, Xvfb, and its resources imported. Fetch the evidence branch and parents. Export HISTORY_GAME, GODOT_BIN and XVFB_BIN as absolute paths. Write the absolute fixture directory to fixture.path beside this file. The fixture is at commit 41e752fba01fe92c2c30c56f135711706d7606ea under tools/minesweeper/evidence/deterministic-sampling/rendered/windows/fixture. Run bash check.sh, bash cold.sh, bash action/trials.sh, bash follow/trials.sh and bash connected.sh sequentially. GUT uses the .godot/phase2r_tests scratch directory. The Windows job source, head and logs are under windows/. Run python3 report.py to validate the outcomes and rebuild the summary.

| Linux timings | Original | Corrected combination |
|---|---:|---:|
| First click to frame, four paired launches | 34.15 ms | 30.73 ms |
| Flag click to frame, three launches per revision | 33.33 ms | 31.08 ms |
| Unflag click to frame, three launches per revision | 30.82 ms | 34.63 ms |
| Identical facts, direct layout call | 5.29 µs | 14.12 µs |
| Alternating foresight, direct layout call | 2,975.47 µs | 10.74 µs |

Windows first click to frame was 32.03 ms originally and 31.95 ms combined. Two of four paired Windows frames and three of four Linux frames were faster. The first-click Linux and Windows dispatch medians are in summary.txt. Each direct-call workload used three launches, 80 calls per launch. Full visible panel pixels and accessibility metadata for all 64 cells matched at four successive stages on Linux. Run bash pixels/trials.sh to repeat the two additional launches. Some Linux logs include an ObjectDB shutdown warning, including the original build. Audio output was disabled and native screen reader and display scanout latency are unmeasured.
