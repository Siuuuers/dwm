# Opening Gallery during startup

The early-open path applies when an initialized title profile has no ending completion, Gallery's resources have loaded, and the existing title transition permits entry. That profile has no record that can invoke replay. The ordinary runtime continues loading. When ready, it binds the existing replay service without rebuilding the empty list or moving focus. A profile with ending completion evidence takes the original path and receives replay services before the first Gallery frame.

## Workloads

The Linux comparison used Godot 4.6.3, Xvfb, Mesa software rendering, dummy audio, the native VGM extension and keyboard input. In each fresh process a probe selected Gallery at the first enabled, drawn title. It checked the Records canvas, localized labels, Artwork and Dialogue, Return and ten keyboard close/reopen cycles. It focused another tab and checked focus and replay binding after full startup. The two empty profiles used 125% text with English or Japanese selected. The English archive control used a Day 7 save with an unlocked passage. Each process used a fresh copy of its fixture. All original fixture files were checked byte for byte after quitting.

The Windows comparison used the baseline and candidate release ZIPs from the normal Windows smoke workflow. Each observer, locale and profile comparison ran on the same Windows 2022 machine with the same executable. The native observer clicked at the first actionable title in DWM.exe and waited for accessible Gallery controls. It checked localized names, six keyboard returns and reopens, stable profile files, and the Day 7 save and identity issuer where present. The instrumented observer ran those release PCKs with the official Godot executable using the rendered probe. Its first-open endpoint was the first Gallery frame. Different observers can produce different absolute times.

Each comparison used one warm-up pair and four scored pairs, with order varied across rounds. The summary reports medians, the ratio of medians, within-pair median change, and the count of pairs with a lower time. An additional Linux archive experiment used two launches of each revision per block, with positions balanced across the four scored blocks. Each row is one fresh process. Physical speech, presentation on a hardware display, other title destinations and complete-game speed remain outside these figures.

[Baseline export](https://github.com/Siuuuers/dwm/actions/runs/47159996432) · [Candidate export and fresh-process save restoration](https://github.com/Siuuuers/dwm/actions/runs/47292869450) · [Windows timing run](https://github.com/Siuuuers/dwm/actions/runs/47293484095).

For an independent Linux reproduction, import disposable checkouts of `86604a57` and `e73df750` with Godot 4.6.3 and the native VGM extension, start an Xvfb display, and run `python reproduce.py --baseline BASE --candidate CANDIDATE --engine GODOT --output trials.csv`. Add `--archive-blocks` and a different output path to repeat the archive control. The original Linux measurement swapped the two tracked scripts in one disposable, fully imported checkout to hold paths and import caches fixed.

## Results

| Input to usable Gallery | English baseline → candidate | Japanese baseline → candidate |
| --- | ---: | ---: |
| Linux, empty | 2,786 → 283 ms | 2,427 → 357 ms |
| Windows release PCK with standard engine, empty | 1,881 → 198 ms | 1,915 → 197 ms |
| Shipped Windows executable, empty | 2,221 → 309 ms | 2,303 → 351 ms |
| Shipped Windows executable, Day 7 passage unlocked | 2,015 → 2,028 ms | 2,040 → 2,034 ms |

All four scored empty-Gallery pairs were faster in each language and observer. Native Windows launch through Gallery improved from 4.76 to 2.84 seconds in English and 4.77 to 2.82 seconds in Japanese. Native archive launch results split two faster and two slower in both languages. The Windows standard engine's English archive first-open was slower in all four pairs, with a paired median increase of 48 ms. Linux English archive first-open was slower in three of the initial four pairs. The balanced duplicate Linux comparison then split two faster and two slower, with a median change of −11 ms. Within-block absolute differences for identical revisions had medians of 51 ms for baseline and 101 ms for the candidate. The archive path has no established improvement.

Some actions that immediately follow an early open were slower. The median paired time to switch to Artwork in the Windows executable rose 23 ms in English and 8 ms in Japanese. Switching to Dialogue rose 44 ms in English and fell 18 ms in Japanese. The comparison includes the Win32 pointer hold and the accessibility polling interval.

The 29 focused regression tests made 640 positive assertions. They cover title hosting, navigation, empty announcements, admission after startup failure, the replay owner, and a passage created, saved, loaded, finished and replayed through three separate processes. The replay-only test initially ran without the creator and loader that produce its input. The complete three-process sequence passed. Two fresh-process probes also quit while Gallery was open during loading or returned to the title and waited for full readiness. Both preserved profile and backup bytes, and the title retained focus after the deferred binding.

The first attempted Linux timing fixture replaced the language preferences object with a string. Startup correctly rejected the malformed profile. It was excluded and all reported comparisons used valid locale preferences.

The `--idle-frames` reproduction option selects Gallery and samples drawn frames during the first three seconds it stays open. It also records the first frame reporting full runtime readiness. Each Linux process runs to both endpoints. The native accessibility timings cover control availability. The idle frame comparison uses software-rendered Linux.

The idle Linux probe confirmed a responsiveness cost during background startup. In the first three seconds after empty Gallery appeared, the median longest frame interval rose from 33 to 115 ms in English and from 36 to 102 ms in Japanese. Both candidate locales had a median of two intervals over 50 ms, versus zero at baseline. Full runtime readiness after the original Gallery input moved from 2.47 to 2.71 seconds in English and 2.52 to 2.85 seconds in Japanese. Earlier access trades some frame smoothness and full-startup time for a much shorter initial wait.

In three additional Linux English launches, the longest sampled intervals were 113, 119 and 140 ms. In all three cases the startup loader advanced from four to five installed runtime owners during that frame, the step that attaches Dialogic. A second 51–56 ms interval crossed the remaining bootstrap stages. These are rendered frame intervals, which include other work done in the same frame. The individual timings and sampled owner indices are in `frame-stages.json`.

On the standard Windows engine running the release PCK, the median longest frame rose from 32 to 84 ms in both languages. Median full runtime readiness after input moved from 1.99 to 2.25 seconds in English and 1.98 to 2.22 seconds in Japanese. Three additional Linux launches timed individual calls in Dialogic startup. Updating its event cache took 61–95 ms, collecting subsystems took 24–29 ms and clearing state took 4–5 ms. Those profiling edits are only in the measurement patch.

[Windows frame timing workflow](https://github.com/Siuuuers/dwm/actions/runs/47294073277) · [Draft PR #703](https://github.com/Siuuuers/dwm/pull/703).
