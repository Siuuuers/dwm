# Scene flag input and record validation

All measurements are Godot 4.6.3 editor runs in the cloud, using a GL compatibility renderer. Baseline is 86604a57, parent is PR #725 at af5ea591, and the prototype is based directly on #725. The candidate run on Windows used e3992a3a. Linux used 6d38a46e, which changes the regression test only. Both use the same game code.

## Player input

The game fixture creates the real challenge and profile owners behind a test command adapter. On the 18×18 scene challenge it reveals cell 323, selects flag mode, and sends a mouse press to cell zero through the SubViewport. It times from just before the viewport receives the event until dispatch returns, and then until the next rendered frame. Each flag and unflag press must produce exactly one action at the correct revision and set the expected public mark. The command history, accessibility labels, public cell data, and flagged and unflagged frame hashes are checked across revisions. The two frame hashes must differ. An initial flag and unflag warm up the fixture. Then twelve of each are measured, with each release outside the press timer. Each revision runs in four independent processes per host. Each reported value is the median of four process medians.

## Profiling and ordinary timings

Instrumented runs compare the original commit and #725. Wrapper functions around selected owner, panel, worksheet and grid methods record start and return times while a press is dispatched. Inclusive time includes the measured child methods. Exclusive time subtracts those child intervals. Calls are counts per press. In the trace raw JSON the historical harness label candidate means #725. The method wrappers and event recording affect these timings. The ordinary comparisons have no tracing code. The label candidate there is the validation prototype.

The probe ends at engine draw. Physical input device and display latency, packaged Windows single-action timing, typical player route frequencies and actual production checkpoint disk latency are outside this experiment. Repeated flagging also lengthens the record's action history.

## Candidate and validation workload

The owner retains at most one record whose structural validation succeeded and whose dictionaries and arrays were all verified read-only. The validated JSON format allows only immutable scalar leaves. Cache hits require exact dictionary identity. The owner compares the command context, completion transaction and command digest on every call. Mutable records, including records with a read-only parent and a mutable descendant, continue through structural validation. The candidate adds a targeted regression test that changes the command hash and corrupts an array beneath read-only dictionaries.

The separate validation workload times 256 calls on a real active challenge record. The repeat pattern uses one frozen instance throughout. The alternate pattern changes between two structurally identical frozen instances every call, and the mutable pattern reuses a mutable copy. The repeated block runs before and after the other two patterns. The report takes elapsed microseconds divided by 256, and the median across four independent processes per revision per host. This workload isolates validation throughput. A player click performs only a few checks.

## Reproduction

report.py regenerates the CSVs from the included normalized JSON files. To reproduce the inputs, the Windows profiling workflow maps workflow.yml, bench.ps1, instrument.py and trace.gdpart to .github/workflows/windows-smoke.yml, tools/single_flag.ps1, tools/instrument.py and tools/trace.gdpart. The ordinary and validation workflows similarly use ordinary.yml and ordinary.ps1 with flag-action.gdpart, or micro.yml and micro.ps1 with record.gdpart. Each workflow installs Godot 4.6.3. Append the corresponding GDScript test fragment to tests/scene/test_scene_challenge_panel.gd in a disposable checkout. For stage profiling apply instrument.py first. For Linux run GUT under Xvfb with a fresh test root, the same test-name filter and the GL compatibility renderer. For the full-validator counts, apply count.py and use count.gdpart. Totals from the count-only run serve as path verification.

[Windows stage profile](https://github.com/Siuuuers/dwm/actions/runs/47367945599) · [Uninstrumented input benchmark](https://github.com/Siuuuers/dwm/actions/runs/47368288930) · [Validation workload](https://github.com/Siuuuers/dwm/actions/runs/47368863149)

## Results

A Linux check counted structural-validator entries on each of 12 flag presses and 12 unflag presses per revision. The original and #725 performed four full validations on every press. The prototype performed two. In that count-only process, summed validation time on a flag press was 4.56 ms on #725 and 2.74 ms on the prototype. Multiple-process whole-input results are below. The final PR head 70223d7f removes a comment to meet the repository lint rule.

| Environment and endpoint | 86604a57 | #725 | #726 |
|---|---:|---:|---:|
| Windows, repeat (µs per validation) | 763.73 | 764.33 | 1.24 |
| Windows, alternate (µs per validation) | 765.68 | 762.81 | 926.91 |
| Windows, mutable (µs per validation) | 767.28 | 760.23 | 756.51 |
| Windows, flag press to dispatch (ms) | 32.98 | 26.78 | 26.84 |
| Windows, flag press to draw (ms) | 91.07 | 77.75 | 80.23 |
| Windows, unflag press to dispatch (ms) | 29.37 | 27.44 | 27.01 |
| Windows, unflag press to draw (ms) | 87.83 | 78.93 | 80.43 |
| Linux, repeat (µs per validation) | 1083.24 | 1198.68 | 1.57 |
| Linux, alternate (µs per validation) | 1097.42 | 1067.42 | 1306.43 |
| Linux, mutable (µs per validation) | 1032.72 | 1150.98 | 1120.54 |
| Linux, flag press to dispatch (ms) | 23.22 | 20.10 | 20.26 |
| Linux, flag press to draw (ms) | 53.90 | 49.38 | 54.00 |
| Linux, unflag press to dispatch (ms) | 21.63 | 20.06 | 20.10 |
| Linux, unflag press to draw (ms) | 51.84 | 50.53 | 53.15 |

The four-process whole-action medians did not establish a visible improvement. Changing frozen record identity on every call increased validation time on both hosts. Reusing a single immutable record was more than 600× faster on both hosts against 86604a57.

45 focused tests passed (903 assertions), as did eight cross-version creation and restore processes covering completed and lost challenge saves in both directions between the original and candidate.

## Reopening an unchanged board

Each host ran four interleaved editor processes per revision. Each process opened the same active board 12 times after one warm-up. Each opening requested exactly one view and sent zero gameplay commands. The public state digest matched across hosts and revisions. The viewport pixels matched across revisions within each host.

| Host and endpoint | 86604a57 | #725 | #726 |
|---|---:|---:|---:|
| Windows open dispatch | 18.16 ms | 17.88 ms | 16.78 ms |
| Windows open to first draw | 76.92 ms | 79.40 ms | 77.28 ms |
| Linux open dispatch | 14.08 ms | 14.78 ms | 13.02 ms |
| Linux open to first draw | 45.73 ms | 47.28 ms | 44.75 ms |

These are medians of per-process medians from Godot 4.6.3 using a test viewport. The Windows candidate dispatch range sat below all four parent results. First-draw ranges overlapped on each host. Release builds and physical presentation remain unmeasured for this action. Run `python reopen-report.py` against the included process records to reproduce reopening.csv. [Windows run](https://github.com/Siuuuers/dwm/actions/runs/47370234626)
