# Return from Computer to the story caption

A mouse click closed the Day 1 six-button launcher or the restored Day 7 Challenge board. The probe timed synchronous input dispatch and the first subsequent post-draw callback. At that callback the Computer was closed, the caption hold was released, the scene tree was unpaused, the full caption text and line ID matched the pre-open values, and keyboard focus had returned to CheckComputer. The original Day 7 manual slot retained its byte digest. This measures the return to reading. Advancing to a subsequent line and physical scan-out are outside the interval.

## Baseline

Original commit `86604a57`, Godot 4.6.3. Each fresh process reads one profile, performs three openings and closings, and exits. Four Linux processes and six Windows processes covered each day. Repeat values use the median of the second and third observations in each process, then the median across processes. Windows used the verified baseline release PCK with the checksum-pinned standard Godot executable. Linux used the imported project with Xvfb and Mesa software rendering. Both used dummy audio.

| Platform | Day | Close | Dispatch, ms | Drawn, ms |
| --- | ---: | --- | ---: | ---: |
| Linux | 1 | first | 14.488 | 29.88 |
| Linux | 1 | repeat | 13.889 | 30.861 |
| Linux | 7 | first | 15.268 | 35.441 |
| Linux | 7 | repeat | 15.638 | 32.216 |
| Windows | 1 | first | 22.649 | 29.493 |
| Windows | 1 | repeat | 22.943 | 28.521 |
| Windows | 7 | first | 19.434 | 26.135 |
| Windows | 7 | repeat | 19.421 | 25.416 |

## Draft caption lookup

The existing draft changes how the pause controller finds a witnessed caption. Its head is `cea852b2573d14bd50c03ea710b82857e95fe416`. Baseline and draft were run on the same host within each paired series, alternating build and day order. The separate baseline-only and diagnostic series were excluded from these comparisons. All times are medians in milliseconds.

| Platform | Day | Close | Baseline draw | Draft draw | Paired change | Faster pairs |
| --- | ---: | --- | ---: | ---: | ---: | ---: |
| Linux | 1 | first | 31.378 | 32.25 | 0.627 | 2/4 |
| Linux | 1 | repeat | 30.055 | 30.696 | 1.588 | 1/4 |
| Linux | 7 | first | 37.093 | 35.184 | -2.459 | 4/4 |
| Linux | 7 | repeat | 31.264 | 34.245 | 2.981 | 1/4 |
| Windows | 1 | first | 29.17 | 29.359 | -1.588 | 5/6 |
| Windows | 1 | repeat | 27.336 | 27.281 | 0.025 | 3/6 |
| Windows | 7 | first | 24.709 | 25.0 | 0.423 | 3/6 |
| Windows | 7 | repeat | 24.554 | 24.868 | 0.827 | 2/6 |

## Synchronous work

The two diagnostic builds add monotonic clock reads around calls in the original Linux revision. Each ran four processes per day. Child timings are nested within their callers. The detailed series also sums each caption control predicate across every rail update during a click. The uninstrumented builds supply the end-to-end timings.

| Day 7 first close | Median ms |
| --- | ---: |
| Close Challenge panel | 0.892 |
| Notify caption listeners | 7.194 |
| Refresh host presentation | 0.383 |
| Resume presentation | 0.07 |
| Retire caption input | 0.013 |
| Synchronize caption controls (inclusive) | 7.157 |
| Synchronize caption processing | 0.016 |
| can_request_next_on_current_line | 0.422 |
| history_admitted | 0.365 |
| load_admitted | 0.234 |
| presented_line_admitted | 0.875 |
| save_admitted | 0.639 |
| settings_admitted | 0.067 |
| transport_admitted | 0.557 |

Focus, board data, accessibility labels on the opened surface and caption digest were checked for both revisions. Native screen reader speech and physical input devices were unmeasured. Godot ObjectDB shutdown warnings appeared in some Linux processes, including the unmodified baseline. The reports reject engine errors and missing draws.

Run `python3 report.py` beside the included logs to verify the records and regenerate the CSVs. The Windows run records and normalized benchmark output are in the evidence archive. The first #728 Windows comparison rejected an export from an earlier revision before sampling. The completed comparison used a fresh export of the measured PR head. The Linux instrument patches are diagnostic only.

[Draft PR #728](https://github.com/Siuuuers/dwm/pull/728) · [Windows baseline](https://github.com/Siuuuers/dwm/actions/runs/47405769643) · [Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/47406872960)

## Keeping reading-control button styles

A separate candidate changes the reading-control rail after the instrumentation identified the cost of updating it. The rail keeps the existing per-button style boxes when only availability changes. A changed Skip or Auto selection rebuilds that button’s styles. Theme and localization configuration still rebuild all styles.

| Platform | Day | Close | Baseline draw, ms | Candidate draw, ms | Faster pairs |
| --- | ---: | --- | ---: | ---: | ---: |
| Linux | 1 | first | 29.559 | 21.706 | 4/4 |
| Linux | 1 | repeat | 28.623 | 17.608 | 4/4 |
| Linux | 7 | first | 36.035 | 24.578 | 4/4 |
| Linux | 7 | repeat | 39.345 | 22.753 | 4/4 |
| Windows | 1 | first | 23.313 | 23.486 | 3/6 |
| Windows | 1 | repeat | 27.053 | 15.889 | 6/6 |
| Windows | 7 | first | 19.837 | 9.697 | 6/6 |
| Windows | 7 | repeat | 19.085 | 8.689 | 6/6 |

Each component process applied 64 changes per block, with 12 blocks per case and four matched pairs. Availability-only projections took 4601.336 → 38.234 µs each (120.35×). Alternating Skip and Auto selection as well took 4762.402 → 1431.129 µs (3.33×).

The close harness captured the full control rail image and all seven buttons’ text, accessible name, tooltip, disabled state, focus mode, geometry and vertical style margins. See the parity CSVs for all paired comparisons. The rail suite exercised five locales, 100%, 125% and 150% text sizes, palette and input changes. The seven-day journey passed all 3,456 assertions.

## Bilingual caption lookup

In a separate Linux Day 7 run, #728 was compared with the original under Japanese-primary and English-secondary settings. Each close returned the original bilingual caption and keyboard focus. Board digest and Japanese Home, Flag and Rules labels matched. The first and repeat draw medians are recorded in extra.csv.

[Rail draft](https://github.com/Siuuuers/dwm/pull/731) · [Rail Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/47407309912)

Japanese-primary and English-secondary Day 7, 150% text, high contrast, large targets. The first close took 33.649 → 34.328 ms, with 3/4 pairs faster.

Japanese-primary and English-secondary Day 7, 150% text, high contrast, large targets. The repeat close took 33.55 → 23.41 ms, with 4/4 pairs faster.

At this revision, PR checks reported 34 successes and 11 skips.
