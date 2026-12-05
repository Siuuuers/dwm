# Deferring a pending Gallery warmup during New Account

The [previous first Shop trace](https://github.com/Siuuuers/dwm/tree/d8f7c42cd9573b6bd7751f626f6f18ed46a08917/tools/player_latency/evidence/first-shop-load) found a Gallery request active on the queued-gameplay experiment when Shop opened. This comparison changes only whether a still-pending Gallery warmup is removed when the player explicitly chooses New Account. An active request is always left to finish. The title screen queues its destinations again when the player returns.

Each host runs six blocks of all three builds, covering all six orders. Baseline is 86604a57. revised.sha identifies the previous runtime scheduling experiment. defer.sha adds the one pending-request removal to that build. Timings use Godot 4.6.3 with a private game-data directory for every launch. Linux uses the imported game with Xvfb and llvmpipe. Windows uses exported release PCKs and the matching standard Godot console executable on one windows-2022 runner. Comparisons are within host.

The driver selects New Account at the first actionable title, waits for the drawn caption, opens the desktop, visits Contacts, Shop and Minesweeper, then closes and reopens the desktop. After the original dialogue and focus checks, it uses the production pause controller to return to title and clicks Gallery on the first drawn title frame. The Gallery timing ends after the mounted Gallery has drawn. Pause opening is outside the return-to-title interval. The route measures an immediate return without player reading time. Data on longer sessions and audible system speech are outside this comparison.

All table timings are medians in milliseconds. The last column counts blocks where deferring Gallery took less time than the previous queue.

## Linux

| Player action | Baseline | Previous queue | Deferred Gallery | Faster blocks |
|---|---:|---:|---:|---:|
| New Account to first caption | 2310.4 | 2201.3 | 2312.1 | 2/6 |
| New Account to first desktop draw | 2422.0 | 2317.8 | 2416.9 | 2/6 |
| Longest full startup frame after click | 286.2 | 270.7 | 271.9 | 4/6 |
| First desktop opening | 110.7 | 112.2 | 109.4 | 4/6 |
| First Contacts draw | 292.9 | 284.1 | 274.9 | 3/6 |
| First Shop draw | 199.6 | 257.4 | 186.2 | 6/6 |
| First Minesweeper draw | 144.0 | 141.6 | 141.8 | 4/6 |
| Return request to drawn title | 51.7 | 50.9 | 54.3 | 2/6 |
| Gallery click to drawn Gallery | 46.3 | 48.8 | 185.4 | 0/6 |
| Return request through drawn Gallery | 101.6 | 99.1 | 239.1 | 0/6 |

## Windows

| Player action | Baseline | Previous queue | Deferred Gallery | Faster blocks |
|---|---:|---:|---:|---:|
| New Account to first caption | 1624.3 | 1639.5 | 1625.3 | 2/6 |
| New Account to first desktop draw | 1708.0 | 1721.7 | 1714.3 | 2/6 |
| Longest full startup frame after click | 185.0 | 188.0 | 197.8 | 1/6 |
| First desktop opening | 80.5 | 83.1 | 82.0 | 4/6 |
| First Contacts draw | 146.3 | 144.8 | 148.4 | 2/6 |
| First Shop draw | 96.3 | 133.0 | 95.6 | 6/6 |
| First Minesweeper draw | 89.6 | 87.8 | 89.7 | 2/6 |
| Return request to drawn title | 36.9 | 35.8 | 35.9 | 3/6 |
| Gallery click to drawn Gallery | 18.6 | 17.8 | 115.6 | 0/6 |
| Return request through drawn Gallery | 55.9 | 53.8 | 152.6 | 0/6 |

## Loader state and behavior checks

- Linux base had idle in 6/6 at the Shop click. Gallery was ready on return in 6/6.
- Linux revised had GalleryScene.tscn in 6/6 at the Shop click. Gallery was ready on return in 6/6.
- Linux defer had idle in 6/6 at the Shop click. Gallery was ready on return in 0/6.
- Windows base had idle in 6/6 at the Shop click. Gallery was ready on return in 6/6.
- Windows revised had GalleryScene.tscn in 6/6 at the Shop click. Gallery was ready on return in 6/6.
- Windows defer had idle in 6/6 at the Shop click. Gallery was ready on return in 0/6.

The deferred build passed 35 focused tests with 344 assertions. Separate Day 7 restores verified the original manual save bytes and matched the baseline dialogue, labels, focus and pixel hashes in four drawer presentations in English and in Japanese/English. All benchmark processes matched reference navigation, launcher accessibility and dialogue output, and finished with focus on TitleReturn in Gallery. Linux reports an unavailable speech synthesizer when the pause surface queries system voices.

## Reproduction

Use a disposable imported checkout containing the recorded revisions. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN, then run bash measure.sh and bash check-game.sh in the evidence directory. The Windows sources and release workflow are in windows/ and src/. Run python3 analyze.py to validate both cohorts and regenerate timing and loader-state CSVs. [Windows release run](https://github.com/Siuuuers/dwm/actions/runs/47458008308)

## One second on the first caption

Four additional matched Linux pairs wait for a one-second game timer after the first drawn caption, then follow the same route. The Shop and Gallery intervals exclude this deliberate wait. Each order runs twice. Reproduce with bash reading/measure.sh followed by python3 reading/analyze.py.

| Timing | Previous queue | Deferred Gallery | Faster blocks |
|---|---:|---:|---:|
| intentional wait | 993.38 | 976.73 | 3/4 |
| shop | 210.46 | 182.44 | 4/4 |
| returned gallery | 39.39 | 211.31 | 0/4 |
| return through gallery | 87.45 | 266.81 | 0/4 |

## Decision

Keep the deferral experimental. Compared with the previous queue, the change makes the rapid first Shop opening faster in every pair on both hosts. It also makes the first Gallery opening after a return to title slower in every pair on both hosts. On Windows the first Shop draw with the change is within one millisecond of the original baseline median. This trial identifies the cost of overlapping that particular preload with gameplay and the cost of skipping it. It does not demonstrate a net improvement across player routes.
