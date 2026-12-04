# Atomic validation during explicit scene saves

The first export of an active scene board validates the outgoing text before the storage hook and validates the promoted file afterward. The final physical reread and its independent schema, locator and canonical content checks follow in SaveManager. We tested two possible changes to the atomic-write callback in disposable game revisions based on draft #727 at 6709f9b.

The first prototype reuses one successful validation of exactly matching text within a write. It uses the existing per-write helper with an initially empty dictionary. The second prototype runs the original document validator on every callback and returns a small success dictionary to storage. Both retain the final physical reread. The prototypes are on measurement branches.

## Median time to complete a save in milliseconds

Four interleaved fresh processes ran per revision per series on each host using Godot 4.6.3 standard. The connected fixture makes 14 deterministic board commands, records a stable checkpoint, writes an 11,050-byte autosave, and then saves three times each to slot 1, quick save and autosave. Each write is followed by a physical read, strict parse, schema validation and comparison with the expected live board. The separate Linux and Windows series used independent timing runs for each prototype. Each row compares revisions measured together.

| Series | Operation | Baseline 86604a57 | #727 | Prototype |
|---|---|---:|---:|---:|
| Linux minimal result | first autosave | 52.17 | 44.13 | 48.37 |
| Linux minimal result | slot_1 write 2 | 45.94 | 36.28 | 31.66 |
| Linux minimal result | quicksave write 2 | 46.18 | 34.53 | 36.78 |
| Linux reuse | first autosave | 62.06 | 51.09 | 34.61 |
| Linux reuse | slot_1 write 2 | 47.57 | 32.88 | 32.56 |
| Linux reuse | quicksave write 2 | 52.64 | 36.19 | 32.60 |
| Windows minimal result | first autosave | 44.20 | 34.42 | 34.30 |
| Windows minimal result | slot_1 write 2 | 34.51 | 24.47 | 24.44 |
| Windows minimal result | quicksave write 2 | 34.43 | 24.35 | 24.38 |
| Windows reuse | first autosave | 45.02 | 34.66 | 30.33 |
| Windows reuse | slot_1 write 2 | 35.09 | 24.40 | 20.25 |
| Windows reuse | quicksave write 2 | 35.56 | 24.45 | 20.36 |

## Fault and timing checks

Four separately instrumented Linux #727 runs recorded exactly two document-validator calls inside the atomic write. Both saw the same text in each run. The outgoing check took 16.25 ms at the median and the check after file promotion took 6.08 ms. The first check includes a cold strict parse. These are instrumented method spans, and other storage work is outside them.

The fault test configures the supported before-write callback to change the test validator’s response after initial admission. #727 and the minimal-result experiment each called the validator three times including recovery and returned indeterminate_commit. The reuse experiment called it once and returned ok. This is an injected refusal in the real storage path. It shows that text identity alone cannot preserve that behavior. Neither experiment was promoted to a game PR.

Timing covers ordinary editor-engine save calls on cloud disks. Release builds, large documents, power-loss durability and UI latency were outside this experiment. Run `python report.py` to regenerate timings.csv and checks.csv from trials.json, trace.json and the fault logs. timings.csv includes the ranges and all overwrite positions. The Windows workflows use bench.gd as tools/live_bench.gd and the corresponding PowerShell driver as tools/single_flag.ps1. The Linux fault test appends fault.gdpart to tests/unit/test_save_manager_parse_cache.gd. DWM_EXPECT_ACCEPTED=1 records the reuse prototype’s changed behavior.

[Windows validation reuse](https://github.com/Siuuuers/dwm/actions/runs/47381956284) · [Windows repeated validation](https://github.com/Siuuuers/dwm/actions/runs/47382288662)
