# First-party runtime copy ownership

The inventory anchors each occurrence to revision `a9e00c4bb3cf7e0c140853726ab8597ca837b766`. The source scan found 1,237 explicit `.duplicate(...)` calls across 141 of the 250 tracked GDScript files under `autoload/`, `scripts/` and `scenes/`. Of those calls, 718 requested recursive duplication. The occurrence column distinguishes calls on the same line. Tests, evidence, import products and third-party addons are outside this baseline. [Baseline tree](https://github.com/Siuuuers/dwm/tree/a9e00c4bb3cf7e0c140853726ab8597ca837b766)

Read the final column for the owner, consumer or remaining question. A retained copy can protect two writable results even when both initially have identical content. A compatibility case identifies an old path whose receipt, saved field or executable contract has its own consumer. A candidate still needs implementation and verification. An investigation or legacy review still needs evidence. These labels describe this review at publication. [Site inventory](runtime-copies.tsv)

## Snapshot operations behind the call sites

| Operation | Ownership in the game |
| --- | --- |
| Create, capture and restore a Run | GameState composes lifecycle, gameplay, Contacts, board and command receipts into a save input. SaveManager stages participant plans, supports rollback, then installs the journal and publishes readiness. A caller can keep its saved checkpoint while gameplay advances. |
| Read or restore caption history | NarrativeCaptionLedger compares its own live view directly. Its public snapshot detaches the history for persistence. DialogicBridge and the narrative restore participant hold staged reading state across native activation. |
| Prepare a board action | DesktopBoardState borrows already frozen fields and detaches mutable fields before retaining a restore snapshot. The older GameStateMinesweeperPort candidate clone runs start or settlement against a separate state owner before publishing its result. |
| Confirm a Quick action | DesktopQuickCommands captures the current day, app and desktop instance. SaveManager retains a separate consent signature so the displayed offer can be cancelled or become stale without changing the owner's decision. |
| Compare a saved checkpoint | SaveManagerNarrativeCheckpointPort reads a bundle's existing snapshot and constructs a reference from its ID, sequence and digest. These operations do not require another mutable snapshot. |
| Change audio or window settings | SettingsOutputTransactions retains a profile baseline across output callbacks, checks revision and generation, and can restore the window after a failed output change. WindowModePort compares the observed native window state. |
| Inspect profile, Gallery or controls | ProfileManager offers separate projections for discovery and bindings. A public full profile remains writable independently of future commits and profile reset. |
| Measure validation or capture display text | SceneValidationTiming records phase durations. OrdinaryReplyEchoState.safe_snapshot escapes and bounds rendered text for a saved reply. The word “snapshot” also appears in validators that only read their input. |

A source count does not establish player latency. The individual PRs record which Linux checks exercised each change and where matched master runs had existing failures.
