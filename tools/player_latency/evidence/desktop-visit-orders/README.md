# First desktop app visits in all six orders

This extends the [earlier three- and four-draft comparison](https://github.com/Siuuuers/dwm/tree/c723703bd501c2adb696f4cad2fb4c4598bcaef0/tools/player_latency/evidence/four-draft-routes) to players who open Minesweeper or Shop first. Baseline is 86604a57. The combined runtime from 3e2b9dae contains #685 and #686, which defer hidden Shop and Contacts theme construction, and #741, which starts loading dialogue layout earlier.

Each fresh English Day 1 process clicks New Account, waits for the authored first caption and opens Computer. It visits Contacts, Shop and Minesweeper for the first time in one of six orders, returning Home between apps. It then closes Computer, reopens it and closes it again. The baseline and combined build each run twice in each order per host, reversing build order for the second pair. Both use Godot 4.6.3, the compatibility renderer and dummy audio. Linux used the same Xvfb/llvmpipe host. Windows release exports ran on the same windows-2022 runner and Godot console binary. Order is balanced; observations for any one exact order are limited to two pairs.

## Player timings

Each interval ends at the first completed frame after the click. The three-app sum includes only the three app opening intervals in that process. Home, title, inter-action gaps and desktop opening are excluded from that sum. The longer sum also includes opening the authored caption, opening the desktop, three Home returns and the first close. It excludes gaps between inputs. The cells show medians by build; faster-pair counts compare the builds within each order and repetition.

| Action | Linux baseline → three drafts (ms) | Faster pairs | Windows baseline → three drafts (ms) | Faster pairs |
|---|---:|---:|---:|---:|
| New Account to first caption | 2614.4 → 2567.4 | 6/12 | 2413.4 → 2399.1 | 8/12 |
| Open desktop | 119.6 → 119.5 | 6/12 | 122.7 → 121.4 | 7/12 |
| Contacts | 169.7 → 109.4 | 12/12 | 141.7 → 89.7 | 12/12 |
| Shop | 265.9 → 160.0 | 12/12 | 198.4 → 132.0 | 12/12 |
| Minesweeper | 171.9 → 154.8 | 7/12 | 143.5 → 143.6 | 8/12 |
| Three app openings, summed | 644.6 → 474.3 | 12/12 | 529.0 → 411.1 | 12/12 |
| Three returns Home, summed | 71.4 → 74.7 | 6/12 | 90.3 → 84.6 | 10/12 |
| First close to reading | 31.6 → 31.5 | 6/12 | 32.0 → 32.1 | 4/12 |
| All measured intervals from New Account through first close, summed | 3502.9 → 3268.9 | 11/12 | 3199.7 → 3041.6 | 12/12 |

### Does the first app matter?

| Action | Linux baseline → three drafts (ms) | Faster pairs | Windows baseline → three drafts (ms) | Faster pairs |
|---|---:|---:|---:|---:|
| Contacts opened first, three-app sum | 619.1 → 474.3 | 4/4 | 533.5 → 402.6 | 4/4 |
| Shop opened first, three-app sum | 725.4 → 492.4 | 4/4 | 522.9 → 406.4 | 4/4 |
| Minesweeper opened first, three-app sum | 650.5 → 451.2 | 4/4 | 537.1 → 412.3 | 4/4 |

### Individual app when first or later

| Action | Linux baseline → three drafts (ms) | Faster pairs | Windows baseline → three drafts (ms) | Faster pairs |
|---|---:|---:|---:|---:|
| Contacts first | 290.3 → 186.4 | 4/4 | 244.0 → 147.2 | 4/4 |
| Contacts later | 133.8 → 89.6 | 8/8 | 90.7 → 75.9 | 8/8 |
| Shop first | 433.0 → 259.1 | 4/4 | 295.4 → 191.0 | 4/4 |
| Shop later | 189.6 → 141.9 | 8/8 | 149.7 → 116.6 | 8/8 |
| Minesweeper first | 211.7 → 199.2 | 2/4 | 193.7 → 192.0 | 4/4 |
| Minesweeper later | 150.1 → 144.0 | 5/8 | 141.0 → 140.0 | 4/8 |

## Checks

All 24 paired comparisons matched active app, title, Home accessibility label, focused node and every visible button inside the app scroll area, including text, accessibility name, disabled state and keyboard focus mode. Each visit returned to the launcher. The final story line, caption text hash, caption availability and focus matched the opening route. The included raw logs and CSV files preserve every measurement. Click timings stop at engine draw completion; physical device and assistive speech latency remain unmeasured.

- base passed 63 bootstrap, title lifetime, Contacts and Shop tests (3221 assertions).
- three passed 65 bootstrap, title lifetime, Contacts and Shop tests (3233 assertions).

The separate Linux Day 7 restore check compared caption line, focus, labels, pixels across four drawer presentations and original save-slot bytes in English and Japanese/English for each build.

[Windows release workflow](https://github.com/Siuuuers/dwm/actions/runs/47465265354)

Use a disposable imported baseline checkout with HISTORY_GAME, GODOT_BIN and XVFB_BIN set. Run measure.sh. With HISTORY_FIXTURE set to the Day 7 issuer-title-profile used in the earlier comparison, run check.sh. The windows directory contains the matched release workflow and driver. analyze.py, verify-windows.py and drawer/check.py verify the retained results.

## Interpretation

The combined drafts reduced the three first app opening intervals in every paired run across all six visit orders on each host. Contacts and Shop were quicker in all 12 pairs per host. Minesweeper's Windows median was 143.5 ms at baseline and 143.6 ms with the drafts; Linux was quicker in seven of twelve pairs. The larger three-app win thus chiefly comes from Contacts and Shop. The median measured intervals summed from New Account through the first close improved 1.07× on Linux and 1.05× on Windows. This is evidence for the three drafts together on this route. It does not attribute a share to each draft or establish a game-wide speedup.
