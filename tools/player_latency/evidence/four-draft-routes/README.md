# Desktop, dialogue layout and challenge priority together

Godot 4.6.3. Baseline is 86604a57b7b52f82a42046539766ea36ff4fe3f6. The three-draft build 3e2b9dae79f5063ebb015cee5e4d8fb495014549 combines #685, #686 and #741. It defers hidden Contacts and Shop theme construction and starts loading the dialogue layout earlier. The four-draft build b27b5d0ae1373c5019fa5920f33009a48aa9ad84 adds #742, which asks the background loader to prioritize the challenge panel when an active scene contains an admitted challenge.

On each route each variant ran once in each of six blocks, using all six possible variant orders. Each launch used a clean data directory. Windows used one Windows Server 2022 GitHub Actions runner per route. Linux used the same machine for both routes, with Xvfb and llvmpipe. Both used the compatibility renderer and dummy audio. OS disk caches were left under host management. Compare builds within the same route and platform.

## Player timings

Medians in milliseconds. The app total sums three first-click-to-draw intervals within a process before taking the median. Title, Home and other intervening time are excluded from that total.

| Action | Windows baseline | Three drafts | Four drafts | Linux baseline | Three drafts | Four drafts |
|---|---:|---:|---:|---:|---:|---:|
| Day 1 New Account to opening caption | 2521.6 | 2498.0 | 2522.5 | 2440.0 | 2454.3 | 2557.3 |
| Day 1 first desktop draw | 119.1 | 118.6 | 120.5 | 113.9 | 111.4 | 115.4 |
| First Contacts draw | 242.2 | 172.3 | 173.0 | 278.8 | 169.3 | 200.7 |
| First Shop draw | 145.3 | 116.0 | 112.9 | 178.3 | 124.4 | 136.9 |
| First Minesweeper draw | 130.3 | 130.0 | 129.4 | 152.6 | 148.3 | 144.5 |
| Three first app openings, summed | 517.6 | 417.1 | 415.9 | 603.3 | 455.7 | 480.0 |
| Day 7 Load to caption | 199.3 | 215.5 | 211.7 | 272.5 | 282.0 | 290.9 |
| Day 7 first challenge draw | 149.7 | 150.5 | 78.3 | 139.7 | 130.2 | 79.8 |
| Day 7 Load through first challenge draw | 422.4 | 442.4 | 371.7 | 512.1 | 520.4 | 481.0 |
| Second challenge draw | 33.8 | 33.6 | 34.1 | 43.7 | 44.1 | 42.1 |
| Third challenge draw | 33.1 | 33.7 | 33.3 | 44.9 | 43.0 | 40.9 |

## Checks and reproduction

The fresh route clicks New Account before runtime readiness, waits for the authored opening caption, uses Check Computer, opens Contacts, Shop and Minesweeper, returns Home between apps, then closes, reopens and closes the desktop. The restored route loads a Day 7 manual save and opens the unstarted challenge three times. Load through the first challenge includes the authored caption reveal and the four process frames before Check Computer. Each process checked caption identity, focus and accessible controls. The challenge checks also compare the rendered panel region across all variants on each host and original slot bytes after quitting.

The four-draft Linux build passed 65 tests in the bootstrap, title lifetime, Contacts and Shop suites. Separate English and Japanese/English Day 7 checks compared four drawer presentations, focus, labels, rendered regions, caption hashes and manual slot bytes against baseline. Gameplay outside those routes, native assistive technologies and physical device timings remain open.

The CSV files include individual samples, min/median/max for every interval, paired differences and per-process background resource readiness. The windows directories include workflow receipts and exact logs. Six samples per variant limit the precision of small differences.

In a disposable imported checkout containing the revisions above, set HISTORY_GAME, GODOT_BIN, XVFB_BIN and HISTORY_FIXTURE (tests/manual/issuer-title-profile from 95bb4f87). Run bash verify.sh, bash check.sh, then python3 report.py. For Windows, both original workflow commits remain reachable through the evidence commit.
- [Fresh Windows run](https://github.com/Siuuuers/dwm/actions/runs/47452151176)
- [Restored Windows run](https://github.com/Siuuuers/dwm/actions/runs/47452151239)
