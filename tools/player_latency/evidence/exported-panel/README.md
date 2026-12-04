# Windows Minesweeper panel startup and Rules

The benchmark opens the production English SceneChallengePanel at 125% on a deterministic, covered 18×18 board. A synthetic port returns a fixed never-started board. No native mouse or keyboard event, scene navigation, asset download, or executable startup is included in its timers. All times are milliseconds. Each process starts with fresh app data. The driver waits for an initial drawn frame before timing the first load.

The baseline is 86604a57b7b52f82a42046539766ea36ff4fe3f6 and the draft is 9918c017304fb7726d2a3db877d1e50331bd5fc9 (PR #723). Each revision runs four times in each Windows mode, interleaved on one windows-2022 runner, Godot 4.6.3, GL compatibility renderer and 1280×720 window.

- Source uses the editor executable with an imported checkout and external driver.
- Packed editor uses the same editor and driver with the archived Windows PCK, after archive and file checksum verification.
- Release uses the archived executable and libraries with a benchmark copy of the PCK exported from the corresponding checkout. The startup scene attaches the driver to a Node. All Windows modes request manual bootstrap so title navigation and background resource loading do not interfere with panel measurement. The report checks the compiled resource hashes for SceneChallengePanel, MinesweeperWorksheet and MinesweeperInformationSheet against the archived PCK. This is a release-template fixture, distinct from player input in a normally launched game.

Open draw measures from uncached panel-script load through the first rendered board. Rules draw measures from calling open_rules through the next drawn sheet, once for the first opening and once after closing it. Timed regions exclude signatures, frame readback and file output. Digests cover the public board view, accessible names, focus, cell geometry, Rules rows and board/sheet pixels. The report compares state across modes, pixels across revisions within each mode, and first versus repeat Rules state and pixels. These are panel-level checks. They do not exercise saves, narrative, sound, or assistive technology interaction.

Use report.py beside a GitHub Actions run log archive named logs.zip to reproduce the Windows tables. The workflow and harness are included. Linux results are a separate eight-process exploratory screen on #723, testing a prototype that delays loading the information sheet until needed. Run linux-report.py beside the linux-*.json files to reproduce linux-screen.csv. The trial order is encoded in the filenames. lazy.py applies the prototype to a disposable #723 checkout.

The Windows measurement branch places windows.yml at .github/workflows/windows-smoke.yml, bench.ps1 at tools/bench_panel.ps1, and panel.gd at tools/bench_panel.gd. The two source archives are Windows validation artifacts from GitHub Actions runs 47159996432 and 47354164359. Their hashes are in builds.json. The #723 archive was produced at a CI merge commit with the same project tree as the draft head. When artifacts expire, rerunning requires the matching archives or newly exported and independently verified equivalents.

[Windows benchmark run](https://github.com/Siuuuers/dwm/actions/runs/47358196408)

## Windows medians

| Package and executable | Endpoint | Baseline (ms) | #723 (ms) |
|---|---|---:|---:|
| source | Panel resource load | 172.63 | 171.97 |
| source | Board drawn | 415.71 | 410.26 |
| source | First Rules drawn | 46.33 | 28.22 |
| source | Reopened Rules drawn | 47.16 | 25.84 |
| packed-editor | Panel resource load | 110.06 | 110.62 |
| packed-editor | Board drawn | 352.37 | 346.16 |
| packed-editor | First Rules drawn | 46.65 | 28.44 |
| packed-editor | Reopened Rules drawn | 47.40 | 26.54 |
| release | Panel resource load | 106.88 | 107.68 |
| release | Board drawn | 352.42 | 351.41 |
| release | First Rules drawn | 47.88 | 28.96 |
| release | Reopened Rules drawn | 48.80 | 26.14 |

On Linux the exploratory delayed sheet load changed the median first board draw from 538.89 to 490.14 ms and the first Rules draw from 40.67 to 58.58 ms. Four observations per build with overlapping board-opening ranges leave uncertainty about the net benefit. The prototype remains outside PR #723.
