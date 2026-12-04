# First Gallery opening

| First Gallery opening | Original | #701 | #701 + #702 | Faster than original | Faster than #701 |
|---|---:|---:|---:|---:|---:|
| Linux, English | 48.9 ms | 54.6 ms | 51.8 ms | 3/6 | 4/6 |
| Linux, Japanese | 130.4 ms | 123.1 ms | 39.2 ms | 6/6 | 6/6 |
| Windows engine, English | 27.4 ms | 28.3 ms | 27.2 ms | 5/6 | 3/6 |
| Windows engine, Japanese | 29.5 ms | 28.6 ms | 21.0 ms | 6/6 | 6/6 |
| Windows accessibility, English | 189.9 ms | 161.7 ms | 179.2 ms | 3/6 | 1/6 |
| Windows accessibility, Japanese | 175.4 ms | 168.9 ms | 172.7 ms | 3/6 | 3/6 |


The comparison used the original game at 86604a57, the row change in #701 at 92cb60df, and the combined row and tab changes at f50e9b94. #702 adds a single deletion on top of #701. The existing localization pass still assigns visible text and accessible names to Records, Artwork and Dialogue before the Gallery is drawn. All three builds used the same engine and hardware within each series.

Each launch restored a Day 7 title profile with one ending record, 836 caption witnesses, empty Artwork and Dialogue, and 125% pixel text. Each series measured six counterbalanced blocks after one warm-up block. A block contained one launch of each build in each language. The table gives per-build medians. The two rightmost columns count paired wins for the combined build. Full paired differences and remaining actions appear in summary.csv.

The Linux and Windows engine probes supplied Enter at the viewport to the focused Gallery button after game runtime and destination readiness. The first-frame clock ended at the next drawn Gallery frame. Linux ran Godot 4.6.3 with Xvfb and software OpenGL. Windows loaded the verified release PCK in the standard Godot 4.6.3 engine. The native Windows run used each shipped executable, waited six seconds after finding the title button, then clicked it and waited for the localized Artwork button through UI Automation. That clock includes the 34 ms pointer hold, tree enumeration, and a 20 ms delay on unsuccessful polls. It uses a separate runner from the engine probe.

The engine route checked all three tab labels, accessible names, Records pixels, tab destinations, focus during keyboard returns and the retained Dialogue tab on reopen. The native Windows route checked the Records, Artwork, and Dialogue controls, localized empty messages and repeated keyboard returns. All three routes compared original profile, slot and issuer bytes after normal exit. Linux sometimes logged the previously observed ObjectDB shutdown warning. These fixtures do not cover populated Artwork or Dialogue, physical display, or speech synthesis.

Opening the Japanese Gallery after readiness improved in all six render comparisons on each platform. Windows native accessibility discovery was faster in three of six pairs against the original per language. English discovery was slower than #701 alone in five of six pairs. Native English Return also measured 63.0 to 66.1 ms and Japanese Return 60.1 to 63.5 ms against the original, with two of six pairs faster for each. The wider comparisons remain in summary.csv.

The original game and the combined drafts also ran a separate Linux test that pressed Enter at the first actionable title frame, before waiting for runtime readiness. That immediate first opening changed from 2605.5 to 2391.5 ms (4/4 pairs faster) in Japanese and 2453.3 to 2649.6 ms (1/4 pairs faster) in English. For clicks after readiness, the title-to-Gallery interval including the preceding readiness wait changed from 2590.9 to 2621.7 ms (3/6 pairs faster) in Japanese. These results preserve startup and visibly separate its cost from the ready-screen input.

The five focused Gallery suites on the combined code passed 30 tests and 878 assertions. An additional parameterized check covered all five supported locales, testing visible text, accessible names, and tab order immediately on mount, on a visible locale change, and on reopening after a hidden locale change. Its suite passed all 278 assertions on baseline and on the combined version. All 34 PR checks that ran passed. Eleven conditional checks skipped.

From the gallery-timing directory, run reproduce.py with --mode tabs, the imported game checkout and Godot executable, an output directory and locale. Use the same engine and display for both versions. For the three-way run, restore the fixture before each launch and test each revision in the order recorded in observations.json. Run report.py next to observations.json, engine.json and native.json to regenerate summary.csv. The additional immediate-title run skips the readiness wait in the benchmark script.

[Draft #702](https://github.com/Siuuuers/dwm/pull/702) · [Prerequisite #701](https://github.com/Siuuuers/dwm/pull/701) · [Windows three-build comparison](https://github.com/Siuuuers/dwm/actions/runs/47287394125)

A separate four-pair Linux trace split the early selection at the destination readiness check. English input to destination readiness went from 2702.0 to 2637.7 ms. The interval from readiness through mounting the Gallery went from 24.5 to 32.5 ms. Japanese input to destination readiness went from 2734.4 to 2677.8 ms. The interval from readiness through mounting the Gallery went from 114.4 to 11.0 ms. Startup proceeds before either Gallery change executes.
