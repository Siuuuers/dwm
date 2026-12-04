# Saved Day 1 flag and unflag in Windows release builds

Two Windows 2022 cloud runners each built baseline 86604a57, draft #726 (70223d7f), and #692 plus #726 (f7e295de) from source with the pinned Godot 4.6.3 release template. The driver is an autoload in the measured PCK. All three variants used the same release executable checksum in both runs. The driver checked release-template and editor feature flags at runtime.

Each runner created a Day 1 save using the original game. Each launch restored that runner’s pristine profile and checked its save hash, reading checkpoint, music playback, launcher accessibility names and reachable footer controls. The benchmark opened the 8×8 desktop Minesweeper board, cancelled one short touch, and issued four mouse and four touch actions. All eight revisions and projection digests agreed across 24 launches. Each recognized gesture sent one command. Each cancelled touch sent zero.

## Measurements

Each number is a median of four process medians in milliseconds. The callback was connected after the game handler. The draw timer stopped at the first frame_post_draw reporting the expected mark. Synthetic input, the Windows cloud renderer, and release data packs containing the driver define this workload. Physical input, scanout, and the 18×18 scene board are outside these measurements.

| Runner | Input and endpoint | Baseline | #726 | Combined |
|---|---|---:|---:|---:|
| First | mouse command callback | 5.28 | 4.79 | 4.54 |
| First | mouse first draw | 31.47 | 31.64 | 31.56 |
| First | touch command callback | 516.47 | 516.82 | 516.66 |
| First | touch first draw | 543.39 | 543.89 | 543.74 |
| Second | mouse command callback | 5.46 | 4.85 | 4.54 |
| Second | mouse first draw | 31.33 | 27.56 | 19.77 |
| Second | touch command callback | 516.64 | 516.60 | 516.31 |
| Second | touch first draw | 543.10 | 528.09 | 535.63 |

The touch timer starts when contact begins. The game requires a 500 ms hold. Range and per-action results are in each runner’s CSV files, including any slower cases.

Run `python compare.py` to reconstruct the tables and verify parity from the normalized trials. The workflow maps probe.gd to tools/gesture_release.gd and seed.gd to tests/manual/seed_music_load.gd. [First runner](https://github.com/Siuuuers/dwm/actions/runs/47374168333/attempts/1) · [Second runner](https://github.com/Siuuuers/dwm/actions/runs/47374168333/attempts/2)
