# Opening a 65-message conversation in Contacts

This cloud comparison uses original master 86604a57b7b52f82a42046539766ea36ff4fe3f6 and the published head of draft PR 688, 7d8a88792738f6cb8c7fba2fb305f707591077bf. The draft includes the immutable-state digest change in PR 687. Each of eight fresh Godot 4.6.3 processes starts a registered synthetic English conversation at 125% text size and issues 65 incoming messages through the game before measuring any clicks. The series alternates revisions in balanced pairs on each host. Linux used X11 and Mesa llvmpipe. Windows used two imported revisions on a single windows-2022 runner. There are four processes per revision. This is a long-history stress case. It does not indicate how often ordinary players encounter a thread of this length.

The first action opens the Contacts app from Computer. The second selects Lavinia's unread conversation. The third scrolls to and clicks the ordinary reply. Dispatch measures time inside the mouse release handler. First post-draw measures elapsed time from release until Godot signals the frame was drawn. The pending-line callback can occur before that frame finishes. Adoption measures the first post-draw observation of the recorded reply. Physical display and screen-reader delivery are outside this workload.

The probe checks read status, accessible names, registered facts, reply ordering, receipt count, the visible and recorded reply, gameplay and scene snapshots, and absence of autosaves. It runs in a fresh test storage root for each process. This series does not exercise save-file round trips, group chats, invitation commands, or other languages.

For reproduction, use a disposable Linux checkout with both revisions available, the project's imported assets, matching native extensions and Godot 4.6.3. Start Xvfb at 1920×1080×24 and export DISPLAY, GODOT_BIN and GAME_CHECKOUT. Run bash reproduce.sh with an empty output directory as its argument. The CSV files contain every sample and the per-revision medians in milliseconds. The trial logs retain assertion counts and the original measurements in microseconds.

## Release to first post-draw frame

| System | Click | Baseline | Draft | Speedup |
|---|---|---:|---:|---:|
| Linux | Launch Contacts | 401.5 ms | 306.7 ms | 1.31× |
| Linux | Read unread thread | 683.0 ms | 315.0 ms | 2.17× |
| Linux | Send reply | 845.5 ms | 383.3 ms | 2.21× |
| Windows | Launch Contacts | 235.8 ms | 186.1 ms | 1.27× |
| Windows | Read unread thread | 630.4 ms | 270.9 ms | 2.33× |
| Windows | Send reply | 794.4 ms | 331.4 ms | 2.40× |

Windows workflow and complete console output: https://github.com/Siuuuers/dwm/actions/runs/47326825138
