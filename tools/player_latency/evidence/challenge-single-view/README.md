# Present the Challenge board once per Computer opening

Baseline `86604a57`. Candidate `e0566b5cfdf6e253f16cfe4037dec57030cd71bb`. The production scene host configures the Challenge and then opens it. Both operations normally pull the same board, validate it, present the worksheet, and publish an update. The candidate shows the board after a successful configuration. If configuration fails, opening retries the normal pull. Standalone opening and configuration still refresh.

Each number is a median in milliseconds. Parentheses give the number of faster matched pairs. Each pair runs both builds on the same machine with fresh isolated profiles. The launcher on Day 1 exercises a separate code path. The Computer on this Day 7 save opens a 64-cell Challenge board.

| Platform | Day | Click to first draw | Click to repeat draw | New Acc or Load to first draw |
| --- | ---: | ---: | ---: | ---: |
| Linux | 1 | 157.9 → 144.2 (3/4) | 43.0 → 38.6 (3/4) | 745.4 → 720.3 (2/4) |
| Linux | 7 | 179.4 → 160.7 (3/4) | 53.6 → 55.0 (1/4) | 718.6 → 628.2 (2/4) |
| Windows | 1 | 93.8 → 91.1 (4/6) | 29.8 → 28.7 (4/6) | 483.3 → 470.7 (4/6) |
| Windows | 7 | 170.1 → 171.5 (4/6) | 49.1 → 47.5 (5/6) | 473.5 → 469.5 (3/6) |

The larger-board component improved in every pair. On the restored 64-cell board, Windows reopens improved by 1.6 ms at the median, and the first draw moved from 170.1 to 171.5 ms. Linux first draws improved in three of four pairs, while reopens were slower in three of four. The full Windows Load-to-board journey split three pairs each way. The change remains experimental. A successful production opening publishes one board-update notification instead of two. The completion and fresh-process tests cover the shipped story listener.

The external input harness clicks an enabled, drawn title after runtime initialization. It creates a new Day 1 game or loads the original English Day 7 slot, waits for the caption to finish revealing, then waits four process frames and a draw. It opens and closes Computer three times. Each repeat measurement uses the per-process median of the two reopens. The first draw ends on the next rendering post-draw callback. Both revisions used Godot 4.6.3. Linux used the imported project with Mesa llvmpipe and Xvfb. Windows used checked release PCKs and a checksum-pinned standard Godot executable on a shared runner. Both used dummy audio. Native speech and physical display latency remain unmeasured.

## Component timing

Each of four matched Linux pairs reopened a 324-cell board 12 times under each preference sequence. Board contents and accessible Home text were checked after each cycle. The baseline pulled the board twice and the candidate once. Failing both pulls kept the panel hidden, and reopening after the owner recovered succeeded.

| Preference sequence | Configure and show, ms |
| --- | ---: |
| Same palette | 30.8 → 23.0 (4/4) |
| Alternating palette | 29.1 → 22.3 (4/4) |

The 868-action seven-day journey passed 3,456 assertions. Separate processes verified an in-progress save and board, reached the terminal board and its single authored continuation, and reopened the completed save. The rendered Day 7 board crop, board digest, focus, available actions, captions, accessibility names and original manual slot contents matched across the tested revisions on each platform. Both release builds use the same executable checksum.

Run `python3 report.py` and `python3 connected/verify.py` with the archived files to reproduce the five data tables and verify the create/load records. The individual trials, timing definitions, benchmark code and candidate patch are alongside this report.

[Windows export](https://github.com/Siuuuers/dwm/actions/runs/47404202222) · [Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/47404871539)
