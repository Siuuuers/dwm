
## Decision

Keep the existing passage layout. Detaching the container during rebuild gave inconsistent action and route results across hosts and languages. The change is confined to a benchmark branch.

The existing import-only font PR improves the first populated English/Traditional Chinese Dialogue draw in all six Linux pairs (204.3 to 160.0 ms) and five of six Windows pairs (41.3 to 20.0 ms). The readability font for Traditional Chinese was initially absent from Godot's cache and present immediately after that click in every bilingual trial. The sum of the eleven click-to-draw intervals fell from 357.1 to 311.9 ms on Linux and from 139.1 to 120.1 ms on Windows. The median repeat Dialogue draw on Windows was essentially unchanged at 12.3 versus 12.2 ms. The English-only first draw rose from 18.8 to 20.1 ms on Linux and from 15.9 to 18.7 ms on Windows. The Windows release PCK grew by 5,000,272 bytes (5.3%). This is additional route coverage for draft PR #695. No additional product patch was promoted.

## Screenshot coordinates

The first timing cohort that sampled pixels used the logical scroll rectangle directly against the rendered image. On a 1024 × 576 Windows frame with a 1280 × 720 logical viewport, that region includes part of the title bar clock. One bilingual block differed across all ten such samples. The CSV preserves this result. A separate validation captured whole frames and the logical viewport size. Scaling the logical passage bounds into the PNG produced bounds (506, 38)–(998, 499) on Windows and (632, 48)–(1248, 624) on Linux, excluding the title bar. Across all 24 first-draw captures (12 matched pairs across hosts and languages), every passage was pixel-identical within host and language. viewport/first-passage.csv records those hashes. The engine-reported viewport transformation also included a window offset on Windows; its separate samples in viewport/regions.csv are not the full-passage check. The raw full-frame validation ran successfully on its second Windows attempt after a font import failure interrupted the first attempt before any trial ran.

[Windows viewport and full-frame validation](https://github.com/Siuuuers/dwm/actions/runs/47461143796/attempts/2)
