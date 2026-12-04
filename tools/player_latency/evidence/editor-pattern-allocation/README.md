# Windowed game opening and Dialogic text event allocations

Baseline 86604a57 creates three Godot RegEx objects for each DialogicTextEvent when constructing a timeline. Runtime caption playback uses none of these fields. The timeline editor's highlighting and completion code reads them, including a direct access by the shortcode highlighter. The draft allocates each pattern on first access and keeps it on that event, preserving object identity and independent mutable patterns.

The comparison is against the game-wide baseline. PR #739 uses a separate optimization in the same file. These measurements isolate the editor pattern change.

## Workloads and units

Godot 4.6.3 standard, compatibility renderer and dummy audio. Windows used one Windows Server 2022 runner. Linux used Xvfb with llvmpipe. Each host ran six interleaved baseline and six draft processes for each workload.

- Parser processes construct six timelines per authored day. Each time measurement includes construction, from_text and process. The first run records the change in Godot live object count and tracked static memory while that timeline is held, before computing any output hash. The summary sums these per-day differences across seven files that are measured one at a time. Memory figures represent Godot's tracked allocator, not operating-system resident memory. Timing summaries take the median of the five repeat parses per day, then sum those medians within each process.
- Fresh rendered processes select New Account, confirm and reach Day 1's first caption. Timing begins before pressing New Account and ends at the first post-draw after the opening caption admits reading history. Each launch checks the caption ID, full text hash and History availability.
- Six additional Linux launches record actual object count and tracked memory immediately before New Account and after the first caption finishes revealing. These are separate from the timing runs.
- Event hashes cover all seven authored timelines' event classes, source text, translation IDs, parsed caption text, character IDs, portraits and source-line mappings. Two isolated editor callback probes compare the character passed to portrait completion, text-effect matches and highlight positions/colors using a test palette. They exercise both changed editor call paths without starting a full editor session.
- Two GUT suites cover independent mutable regular expressions, text classification and playback state. The Day 7 save fixture at 95bb4f87 under tests/manual/issuer-title-profile is loaded from a copy in English and Japanese/English. The comparison checks caption, accessible Save drawer labels, focus, rendered region, and slot bytes after four openings.

On an imported disposable Linux checkout, set HISTORY_GAME, GODOT_BIN and XVFB_BIN. Set HISTORY_FIXTURE to the Day 7 fixture. Run verify.sh, check-save.sh and live-check.sh with Bash. The Windows workflow commit and run are under windows/. Use report.py and restore/check.py to verify the logs and regenerate the CSVs.

## Results

| Median | Windows baseline | Windows draft | Linux baseline | Linux draft |
| --- | ---: | ---: | ---: | ---: |
| Live objects, summed per timeline | 7,281 | 2,283 | 7,281 | 2,283 |
| Tracked bytes, summed per timeline | 12,639,020 | 10,679,804 | 12,813,764 | 10,734,596 |
| Repeat parse time, summed across days | 68.00 ms | 63.14 ms | 116.02 ms | 111.08 ms |
| New Account through drawn opening | 281.95 ms | 284.50 ms | 409.64 ms | 418.20 ms |

The 4,998-object difference corresponds to three unused pattern objects for each of 1,666 caption events. During normal Linux play, median live objects at the settled opening fell from 5,615 to 3,350. Godot tracked 110,967,004 bytes and 109,966,774 bytes respectively. Opening latency had a higher median on both hosts and overlapped within individual trials. This is a memory improvement with a modest parser timing improvement.
