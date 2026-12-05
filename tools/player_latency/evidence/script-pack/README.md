# Windows script packaging and player latency

This benchmark changes only the Windows Desktop preset from compressed GDScript binary tokens (mode 2) to uncompressed binary tokens (mode 1). Both packs contain the desktop draft changes #685, #686, #691 and #741 over 86604a57. One Windows 2022 cloud runner and Godot 4.6.3 ran both packs with the compatibility renderer. Each of six app-opening orders ran twice with each pack, reversing the pair order on the second pass. Each of the 24 processes used fresh app data. The engine console loaded each Windows release pack. The comparison covers the first visit to each app on Day 1.

| Median elapsed time (ms) | Compressed | Uncompressed | Pairs faster uncompressed |
|---|---:|---:|---:|
| Engine start to usable title | 1967.51 | 1969.28 | 5/12 |
| New Account to dialogue | 1829.59 | 1833.33 | 4/12 |
| Open desktop | 93.15 | 94.69 | 6/12 |
| Contacts first opening | 67.14 | 68.48 | 6/12 |
| Shop first opening | 96.34 | 97.09 | 4/12 |
| Minesweeper first opening | 96.52 | 104.37 | 5/12 |
| Sum of three first openings | 286.19 | 293.80 | 3/12 |
| Sum of measured actions from New Account through desktop close | 2288.95 | 2304.60 | 4/12 |

App openings include input dispatch through the measured drawn frame. The route sum excludes time between actions, process launch, and the separately recorded desktop reopen. Engine-to-title begins at Godot's time origin. The paired differences and separate dispatch samples are available in the CSV files. These measurements include frame scheduling and any concurrent background resource work.

The compressed-token PCK was 93,570,392 bytes and the uncompressed-token PCK was 100,903,784 bytes. The Windows executable hash was identical.

Every pair matched for launcher controls, app controls, semantic keyboard focus, final dialogue ID, caption digest and focus restoration. A separate clean export of the Windows preset on Linux compared every archive member and decoded each GDScript token stream with Zstandard. See token-audit.txt for the counts and digest. This covers script content and the measured desktop route. Existing saves, other story days, board outcomes and accessibility outside the route were not separately exercised here.

Run `python3 analyze.py` and `python3 verify-windows.py` to recheck the Windows records. The run receipt and raw logs are under windows/. To repeat the token audit, set AUDIT_GAME to a disposable checkout of 86604a57, set GODOT_BIN to Godot 4.6.3 and run `bash export-audit.sh`. The local audit uses ZIP containers so every exported member can be read directly. Timing measurements use Windows PCKs.
Keep compressed script tokens for the Windows export. Uncompressed tokens increased the pack by 7,333,392 bytes and improved the combined first openings of Contacts, Shop and Minesweeper in only 3 of 12 matched pairs. The median combined time was 286.20 ms compressed and 293.80 ms uncompressed.
