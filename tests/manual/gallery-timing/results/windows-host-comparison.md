Both Windows comparisons used the same baseline and candidate release archives on a fresh runner for each series. A third runner performed the same actions with two copies of the baseline archive. Each series used one warm-up block and six scored process pairs per language. Reopens use the median of six keyboard-driven repetitions within each process. The first-open clock includes the 34 ms pointer hold. All destination clocks include Windows UI Automation discovery with a 20 ms sleep between unsuccessful polls. Every launch checked the localized controls, focus, original profile, issuer and slot.

Values show median paired changes. Negative is faster. Counts give the pairs in which the second package was faster.

| Windows action | First comparison | Second comparison | Identical baseline copies |
|---|---:|---:|---:|
| English first open | +15.3 ms (1/6) | -0.4 ms (3/6) | +11.8 ms (2/6) |
| English repeated reopen | -0.0 ms (3/6) | +0.6 ms (2/6) | +1.6 ms (0/6) |
| Japanese first open | +5.6 ms (2/6) | -23.6 ms (5/6) | -4.8 ms (4/6) |
| Japanese repeated reopen | -3.4 ms (4/6) | -0.8 ms (3/6) | +0.4 ms (2/6) |

[Original comparison](https://github.com/Siuuuers/dwm/actions/runs/47281941622/attempts/1) · [Second comparison](https://github.com/Siuuuers/dwm/actions/runs/47281941622/attempts/2) · [Identical-package control](https://github.com/Siuuuers/dwm/actions/runs/47282943585)

The first English opening was slower on the original runner, essentially tied on the second, and differed by 11.8 ms between identical baseline copies on the control runner. This workload gives insufficient evidence for an English-specific code path. Japanese repeated reopening showed a smaller advantage on the second runner. English keyboard return to title was slower in 11 of 12 measured pairs across the two code comparisons, with median paired increases of 1.6 and 3.2 ms. The identical-package control differed by 0.1 ms on that action. The published CSV covers all six timed actions.
