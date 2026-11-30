# Game package size and interaction timings

Baseline cffa6a05. Local runtime comparisons used Godot 4.6.3 on Linux. Package sizes use the Windows export preset. The PCK measurement isolates the data pack. The ZIP comparison uses the same deflate setting on each PCK and excludes the game executable.

| Gallery artwork measurement | Before | After |
| --- | ---: | ---: |
| Five source PNGs | 20,009,299 B | 15,318,397 B |
| Windows data pack in the artwork-only build | 106,898,904 B | 96,530,904 B |
| Compressed data pack | 88,226,947 B | 85,633,566 B |

All five pictures were fully opaque. Their 1920 × 1080 dimensions, pixel values after conversion to RGBA, texture IDs and import mode were preserved. The rendered checks included Gallery and Scene display across five languages. First-draw timings overlapped.

| Mounted Minesweeper board | Median pointer handling before | After | Cells redrawn per ordinary crossing |
| --- | ---: | ---: | ---: |
| 64 cells | 56.52 µs | 12.50 µs | 64 → 2 |
| 256 cells | 206.14 µs | 30.25 µs | 256 → 2 |
| 484 cells | 422.89 µs | 47.28 µs | 484 → 2 |

Each size received 1,536 pointer movements per build through the mounted viewport. Framebuffer bytes matched. The tests included leaving a cell while holding the right mouse button. Measurements describe input handling rather than whole-frame FPS.

During Day 1 dialogue, the caption and button checks frequently receive the exact frame already held by the reading session. Reusing it saved median paired times of 44 µs on line 001 and 53 µs on line 007. At each line the comparison alternated within 31 pairs of 30 complete caption-layer updates. Independently reconstructed frames still use structural comparison. Caching the Continue translation separately produced no measurable advantage and was left out.

The gameplay-state validator previously opened the narrative-variable file for an empty dictionary. A captured Day 1 gameplay record took median 53.8 µs before and 26.6 µs after skipping that read, across six measured process pairs of 1,200 validations following two warm-up pairs. The nonempty unregistered-ID check returned the same refusal. This measures only the gameplay validator.
