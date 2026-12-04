# First desktop visit after dialogue layout warmup

The layout cohort compares baseline 86604a57 with draft #741, cef8e4fd. The contacts and shop_first cohorts compare #741 alone with #741 plus draft #686 at a277b81a. The restore cohort compares 86604a57 and #741 using an existing Day 7 manual save. The combined revision is confined to the benchmark.

## Workloads

Every comparison launches six processes per revision per host, alternating revisions in balanced blocks. Windows Server 2022 comparisons run within one Actions job per cohort. Linux uses Xvfb and llvmpipe. Both use Godot 4.6.3 standard, compatibility rendering and dummy audio. Each process gets a private data directory. The services run in production startup mode. These observations use the engine's post-draw event. Physical input and display latency, speech output, and OS-level cold disk caches are outside the measurements.

A real pointer clicks New Account on the first drawn enabled title, before runtime readiness. On the first Day 1 frame with reading History admitted, another pointer click opens Check Computer. The script records the loader's per-resource readiness immediately before the click. It opens Contacts, Shop and Minesweeper with the launcher buttons, uses Home after each, closes the computer, reopens it, and returns to the same caption. The combined comparisons also revisit Contacts and check that it retains the original window instance. shop_first swaps the first two app visits to test dependence on visit order. These are ordinary English profiles with the game's default reading timing.

Each measured action starts before the pointer motion, press and release. samples.csv records synchronous dispatch and time through the next draw. The sum_first_app_openings row sums each process's first three app openings, excluding Home, desktop, revisit, and untimed verification. summary.csv shows per-cohort minima, medians and maxima. Compare revisions within the same cohort. The independent Windows runner allocations can differ between cohorts.

The restore route uses the existing fixture at 95bb4f87 under tests/manual/issuer-title-profile. It loads the Day 7 slot through the title drawer, reads the complete restored caption, and opens and closes the registered challenge three times without starting it. Each process checks its accessible Home label, focus, challenge state, rendered region, return to the saved caption, and original manual slot bytes. The Day 1 route checks six launcher names, enabled states and focus modes, visible foreground app and focused controls, and the restored opening caption's text hash. The combined runs additionally compare the three Contacts rows, visibility, focus modes, Back to desktop label, font size and rendered region on first visit and revisit.

## Reproduction

Use an imported disposable Git checkout containing the revisions recorded under rev and combined/rev. Set HISTORY_GAME to its path and GODOT_BIN and XVFB_BIN to the Godot and Xvfb executables. Set HISTORY_FIXTURE to the Day 7 fixture for the restore cohort. Run verify.sh with Bash in the top-level, combined, shop-first and restore directories; run check-tests.sh for the focused suites. The Windows folders record the exact independent diagnostic commits and job URLs. Run report.py to validate all recorded samples and regenerate the CSV files. In filenames, base is the earlier revision and trace is the later revision within the named cohort. Both sides use uninstrumented game code.

The three cohort compares 86604a57 directly to a benchmark-only Git merge of #741, #686 and #685 (Shop temporary font setup). It uses the Contacts-first route and additionally checks the Shop card IDs, accessible names, availability, visibility, purchase control and displayed region. The focused bootstrap, New Account title lifetime, Contacts and Shop suites run on the resulting combined revision. The combination is available from three-drafts/rev and the Windows diagnostic branch history. No gameplay change is published to master by this measurement.

## Results

Medians in milliseconds from click to the first engine post-draw, six processes per revision and host. The three-app sum uses paired actions from each launch.

| Comparison and action | Windows | Linux |
| --- | ---: | ---: |
| #741, first desktop | 108.95 → 106.33 | 112.19 → 117.02 |
| #741, restored Day 7 challenge | 195.87 → 200.77 | 136.24 → 144.62 |
| Add #686 to #741, Contacts first | 264.97 → 190.82 | 294.17 → 182.61 |
| Add #686 to #741, Shop after Contacts | 158.50 → 217.60 | 193.09 → 267.97 |
| Add #686 to #741, Shop first | 328.01 → 331.43 | 417.76 → 381.29 |
| Add #686 to #741, Contacts after Shop | 102.50 → 88.27 | 113.42 → 87.25 |
| Three drafts vs baseline, Contacts first | 214.52 → 155.61 | 316.03 → 199.16 |
| Three drafts vs baseline, Shop after Contacts | 129.08 → 103.35 | 192.36 → 127.76 |
| Three drafts vs baseline, Minesweeper third | 116.16 → 116.54 | 144.62 → 141.53 |
| Three drafts vs baseline, three-app sum | 458.19 → 375.99 | 662.57 → 465.89 |

Desktop scene readiness was true at the first launcher click in every matched #741 comparison. The first restored challenge drawn-frame ranges overlap across revisions on both hosts. A Contacts-only font change shortens its own first open but leaves more time in the subsequent Shop click. The direct three-draft comparison includes the Shop fix and measures both visits in the same processes. These comparisons establish the observed order dependence. They do not isolate a specific font or engine subsystem as its cause.

All five Windows workflows and all Linux timing processes completed. In separate combined-revision save checks, baseline-created Day 7 copies loaded the same caption in English and Japanese/English, with matching drawer images and focus and unchanged slot bytes. Per-action ranges, small regressions and repeat visits are in summary.csv.
