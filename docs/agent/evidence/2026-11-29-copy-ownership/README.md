# First-party runtime copy ownership

The inventory anchors each occurrence to revision `a9e00c4bb3cf7e0c140853726ab8597ca837b766`. The source scan found 1,237 explicit `.duplicate(...)` calls across 141 of the 250 tracked GDScript files under `autoload/`, `scripts/` and `scenes/`. Of those calls, 718 requested recursive duplication. The occurrence column distinguishes calls on the same line. Tests, evidence, import products and third-party addons are outside this baseline. [Baseline tree](https://github.com/Siuuuers/dwm/tree/a9e00c4bb3cf7e0c140853726ab8597ca837b766)

Every baseline occurrence has a disposition. The final column names the caller, owner, mutation, or contract that explains it. The seven-day story currently authors no Contact replies. The planned render, acknowledgement and commit functions remain supported.

| Disposition | Baseline occurrences | Interpretation |
| --- | ---: | --- |
| Removed | 175 | The redundant call or the obsolete owner was removed. |
| Narrowed or simplified | 14 | A smaller object or fewer branches now need a copy, or one operation builds the required result directly. |
| Retained | 1,023 | The row identifies the owner or consumer that requires an independent value under the current contract. |
| Retained for compatibility | 21 | Historical data or an explicitly retained integration still exercises this contract. |
| Test-only | 4 | Debug marker fixtures use these copies to exercise notification and frontier behavior. Production uses the Scene reading schema. |

At the code tree tested for the completed batch, the same search finds **1,060 explicit calls, including 620 recursive calls**. The ledger classifies what happened to each original occurrence. The final search also reflects changes in how the remaining copies are expressed. [Site inventory](runtime-copies.tsv)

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

## Cases where sharing changes the game

| Player operation | What breaks if the objects share storage | Simple alternative already used where possible |
| --- | --- | --- |
| Render a Contact reply, then acknowledge it | A live callback can edit the caller's command or rendered line between validation and commit. The Contacts owner needs the exact message the player acknowledged to match its pending receipt. | Borrow immutable registration and read-only context during lookups. Keep private copies of the two mutable arguments across the callback. [Acknowledgement check](../../../../tests/unit/test_scene_contact_events.gd) |
| Retry a Shop purchase after a refusal | The first attempt can change the proof and occurrence supplied to it. Retrying those changed values would submit a different purchase or invalidate the original receipt. | The port retains the issued request, gives each attempt its own writable inputs, and reuses the original quote. GameState reads the handed-off inputs directly. [Purchase retry check](../../../../tests/unit/test_scene_shop_presentation_port.gd) |
| Cancel or replace a Quick status message | The caller can update the original condition from revision 1 to 2, and another caller can edit a returned binding to 9. If either changes the stored 1, later expiry or announcement compares against the wrong status. | Keep only the condition and presentation facts. The backup port already returns SaveManager's fresh capability directly. [Binding check](../../../../tests/unit/test_quick_status_edge.gd) |
| Inspect profile settings | A caller sets music volume to 0.1 in a returned snapshot. The profile must still read 0.8 until a preference commit succeeds. A shallow fork would still share the audio dictionary. | Read a single preference for a single-value query. Detach nested state when the caller receives the complete writable profile. [Profile snapshot check](../../../../tests/unit/test_profile_manager.gd) |
| Open the Minesweeper panel | Every panel can share the same frozen list of available actions. A mutable board or receipt, on the other hand, cannot become durable just because the view displayed it. | The panel now borrows ordered immutable lists. Command preparation and restore still isolate state when it can diverge. [Panel ownership check](../../../../tests/unit/test_minesweeper_panel_port.gd#L219) |

The claim for each retained site is limited to its current callers and data contract. A different API can sometimes remove a copy by returning a scalar, accepting ownership, or guaranteeing deep immutability. Those substitutions preserve behavior only when the caller actually needs the smaller result or accepts that ownership contract.

## Matched Quick Save measurements

The existing rendered F5 benchmark ran in eight fresh Godot 4.6.3 processes. Each used its own player data, the same X11 software renderer, and the same short reading position. Two pairs measured the first save and two measured the fourth save. Revision order reversed in the second pair. Each process verified the on-disk save and the current caption and gameplay state. The fourth-save case does not model a longer history. [Benchmark](../../../../tests/manual/benchmark_f5_save_latency.gd)

| Input to the frame that displayed Saved | Baseline a9e00c4b | Interim batch 63287842 |
| --- | --- | --- |
| First save, two processes | 107.9 and 99.8 ms | 55.0 and 149.0 ms |
| Fourth save, two processes | 61.4 and 66.2 ms | 221.6 and 93.0 ms |

The fourth save was slower in both sampled pairs. Other suites were active on the cloud host, and the timings vary considerably across fresh processes. These samples establish neither a speedup nor a cause for the slower observations. They apply only to the two revisions shown. [Individual measurements](quick-save-timing.tsv)

The final combined code at local revision `46a20de4` went through the same eight-process comparison.

| Input to the frame that displayed Saved | Baseline repeat | Final combined code |
| --- | --- | --- |
| First save | 57.8 and 59.0 ms | 52.9 and 70.8 ms |
| Fourth save | 62.3 and 59.7 ms | 58.9 and 56.4 ms |

All eight processes passed their gameplay, caption and on-disk assertions. Two pairs per case on this software renderer give no basis for a player-latency claim on Windows.

## Current-save and ending-player follow-up

The current game writes Save9 with a Run9 snapshot and an ordinary Scene lifecycle. Backup checks both versions before offering Load. The authored Day 7 passage owns its last caption, Finish, and return to title. The approved retirement of the separate ending player removes its playback commands, caption handoff, Pause and restore plans, and terminal snapshot reconstruction. The original ledger above records the contracts that existed before that decision.

At `12e252a`, the same first-party scan counts **1,006 explicit copies, including 591 literal recursive copies**. A rendered Linux check entered the shipped Day 7 route at Day7.A, read the 22 final passage captions, finished, selected the unlocked Gallery passage, and replayed its first caption. The completed Run and its discovery receipt survived replay. The current Pause → Load check separately exercised the saved caption handoff. These changes were checked on Godot 4.6.3. No new frame-time benchmark was run. [Day 7 and Gallery journey](../../../../tests/integration/test_authored_passage_finish.gd) · [Pause and Load](../../../../tests/integration/test_scene_pause_load.gd)

## Follow-up on master 9855403

The 1,006 explicit calls on this revision reconcile to the baseline ledger. Of these, 989 match their original source lines and 17 are rewrites with identifiable owners. The 591 literal recursive copies are included in the 1,006. A separate source scan found 74 direct self-call expressions in 38 functions. These counts describe source code, not execution frequency.

| Owner | Change and evidence |
| --- | --- |
| Quick Save and Load | The candidate already owns the action. SaveManager retains the consent signature string while the UI receives the writable condition. Quick-action tests exercise cancellation, real writes and stale consent. The rendered Pause → Load test restores the caption and releases custody. |
| Profile | Restore Controls supplies its changed fields to the shared reset commit. That commit validates and detaches the candidate before writing it. Reload and input-publication checks cover the public operation. |
| Minesweeper | A subsequent accepted move constructs the two-field retry receipt directly. Extended restored records keep their extra fields. The board-state suite exercises both shapes. |
| Day advance | Current Scene receipt validation reads a fixed field list. The older calendar shape adds its two fields only when needed. The identity-port suite exercises both forms and retries. |
| Shop | A refresh projects the catalogue once. Availability and legal quantity are the variable purchase limits in that projection. The view compares them directly and keeps its detached row baseline across presentation changes. |
| Accessibility | The historical tree-wide settings pass had only fixture callers. Removing it eliminates four recursive workers. Mounted controls own presentation, and DialogicBridge still reads the reduced-motion preference. A rendered transition verifies the destination appears without a captured image or a tween. |

The follow-up tree has 1,001 explicit calls, including 591 literal recursive copies. The count excludes work avoided inside the shared profile validator and on repeated Shop refresh. No new latency benchmark was run.

## When sharing changes the result

At `8f71f5e3`, first-party game scripts contained 1,000 explicit calls, including 590 literal recursive copies. We ran the same existing Profile test in three fresh Godot 4.6.3 processes. Only the body of `get_profile_snapshot()` varied between the three local runs.

| Value returned by the getter | Live volume after the caller edits the returned snapshot to 0.1 | Assertions passed |
| --- | ---: | ---: |
| `_profile.duplicate(true)` | 0.8 | 13/13 |
| `_profile.duplicate()` | 0.1 | 10/13 |
| `_profile` | 0.1 | 10/13 |

Both alternatives let the caller reach the live nested audio dictionary. Two more assertions detected edits to visited-line history through a returned result and a signal payload. These are changes in memory before any preference commit. The experiment did not measure on-disk corruption. [Original Profile test](https://github.com/Siuuuers/dwm/blob/8f71f5e39fa6add6e81cb2e324d234e115a5e65c/tests/unit/test_profile_manager.gd)

A separate panel test passed 11 assertions. It changes the caller's board cell after publication and checks that the displayed cell keeps its previous mark. It also checks reference identity: the grid and its cells read the panel's one board projection directly. That establishes both where an independent value is needed and where it is safe to share. [Panel publication test](../../../../tests/unit/test_minesweeper_panel.gd)

## Profile reads and game handoffs

`get_profile_snapshot()` returns a recursively read-only dictionary. Repeated reads share the same object until the Profile changes. A caller retaining it across a purchase, restore or newly staged caption can still read the previous values. The same contract applies to the Profile in a restore notification or rollback capture. For a single preference, use `set_preference`. An empty preference batch returns the current immutable snapshot. The on-disk format stays the same.

When a new caption arrives after publication, staging takes a shallow copy of the root and detaches only the history collections it will edit. A duplicate caption with no new discovery reuses the published root. The ownership tests cover a second variant on an already visited line, a library-only discovery, and an empty preference batch. [Caption tests](../../../../tests/unit/test_profile_caption_witnesses.gd) · [Profile tests](../../../../tests/unit/test_profile_manager.gd)

Two reading capture and restore sites reuse the frozen reading from the retained Scene session. The Scene Challenge panel adopts the board projection built by the physical owner. Pause Quick status compares the current source with the snapshot already retained by the status label. Preparing a board spec reads the round identity and ordinal without capturing rollback state. Settings reads the necessary preference groups and compares revisions.

The candidate has 998 explicit `.duplicate(` sites in first-party game scripts, including 585 literal `.duplicate(true)` sites. The baseline had 1,000 and 590 respectively. The totals include shallow copies that allow untouched branches to remain shared. They count source locations, regardless of how often players reach them.

### Matched Linux measurements

Four fresh Godot 4.6.3 processes per revision loaded the same 133,361-byte authored Day 4 Profile with 469 witnesses. Runs alternated in the order baseline, candidate, candidate, baseline, repeated twice. Each admitted 32 more real captions, retained the original snapshot and reloaded identical final Profile bytes. The table gives median elapsed milliseconds.

| Operation | Baseline | Candidate |
| --- | ---: | ---: |
| Initialize and obtain first snapshot | 49.955 | 59.404 |
| Read the same whole Profile 100 times | 75.151 | 0.032 |
| Stage and look up 15 new captions | 0.943 | 1.059 |
| Stage, look up and read a whole snapshot for each of 16 new captions | 14.072 | 6.901 |
| Stage and look up the same caption 100 times | 4.901 | 6.991 |
| Flush the Profile | 128.229 | 138.441 |

The read-heavy operations improved. Initialization, staging without whole snapshots and flushing took longer in this sample. Median full process time rose from 1.394 to 1.423 seconds. These measurements cover Profile operations on Linux and do not establish a frame-rate improvement.

## Copies during caption, board and Shop actions

- Ordinary dialogue and Gallery replay validate the current caption against the bridge’s retained frontier before acknowledging it. Returning another copy of the frontier had no consumer. The bridge keeps the proof used to admit the next action.
- A successful reveal, flag or chord changes the board of the current Minesweeper attempt. The board owner now keeps the same identity object across these moves. Committing an independently prepared candidate still detaches the supplied identity.
- Shop refresh compares its new display rows with the rows already held by the mounted Shop. The projection constructs each row from the provider’s data, so a subsequent change to the catalogue cannot modify the previous display rows. The purchase button consumes the immediate success flag. Connected tests check the debit, inventory and recorded transaction after a click.

Eight fresh Linux Godot 4.6.3 processes alternated the old and new Shop implementations, four per version. Each mounted the real Shop, bought one item for 45, checked its receipt and inventory, and waited for the sold-out display. Median open-to-painted time was 300.73 ms before and 288.32 ms after. Purchase-to-painted time was 48.08 ms before and 45.19 ms after. The synchronous changed-catalogue refresh measured 6.83 ms before and 7.20 ms after. The measured ranges overlap across versions. These results establish a smaller state representation and no demonstrated player-visible speedup.

Contacts rows display localized text. They no longer retain a second frozen copy of each message’s full presentation in node metadata. The Contacts owner retains the saved context. On a disk-backed Profile startup, storage already detaches the validated document before handing it to ProfileManager. The Profile validator can return the checked parse result directly. ProfileManager publishes the received document read-only, and subsequent caption staging preserves its original values.

The runtime inventory moved from 585 to 579 literal recursive-copy sites and from 998 to 992 explicit duplicate sites overall. The board improvement changes how often an existing copy runs and therefore does not appear in either reduction.

## Scene owners and calendar retirement, November 30

At code revision c9d12580, literal recursive container copies under autoload, scripts and scenes fell from 579 to 347. All explicit duplicate calls, including shallow copies, fell from 992 to 762. These are source occurrences. GameState.to_save_dict also still takes a dynamic depth flag. Count the literals with `git grep -o -F '.duplicate(true)' <revision> -- autoload scripts scenes | wc -l`.

The registered Scene, Profile, board and checkpoint owners now share more read-only inputs. Drift checks compare live fields with the captured checkpoint in place. Calendar-only paths retired in this batch included board startup and dating effects. Save9 inspection and backup, registered Scene play, and Shop quantity rules retain their production entry points. A stored schema-3 and schema-4 Profile attempt fixture covers reading historical ledger data after removal of its calendar writer.

On Linux Godot 4.6.3 the connected apps create and fresh-process load suites passed 211 and 46 assertions at c9d12580. They verified the physical save, caption, purchase and Challenge board. The real authored week in candidate testing passed 8,024 assertions across create, load and replay, displaying 830 distinct captions on the default route. Alternate story branches and Windows export were outside that run. The short terminal test uses a separately exported fixture registration.

The unchanged baseline and candidate both exhibited an older Day 7 layout fixture failure at the reduced window height. The historical journal fixture group also had 17 failures on both versions. Two calendar schedule authoring checks still refer to health effects outside the current effects vocabulary. Full CI and a game-wide timing benchmark were not run.

## Current Scene ownership and retired calendar entry points

At 642b1050 there are 191 literal recursive-copy sites (from 347) and 620 total duplicate calls (from 762). A separate optional depth parameter remains in the calendar projection. Current creation, loading and cold compensation use Scene state. Registered caption data, immutable board records and stable checkpoint inputs retain a single owner. Shop retries retain an immutable purchase request. Only new receipts, spent currency and other edited fields need a new value.

The pinned Linux Godot checkout completed the registered authored week in three X11 processes. Create passed 4,288 assertions, fresh-process Load passed 3,419 and ending replay passed 320. The two connected Shop and Challenge processes independently restored a physical slot. Focused suites also checked historical slot inspection, restored inventory isolation, cold compensation, native Pause and the first revealed Challenge cell. The initial editor import emitted a Dialogic text-event loader error while indexing scripts; repeating the import succeeded. No alternate-platform build or blanket CI run was made.

## Registered game data and archive records

The Profile validates a candidate, persists it, and publishes that version read-only. A controls rebind replaces the affected action rows and retains the earlier mapping for review. The allocation store publishes immutable requests and receipts so retry can compare the original transaction. A checkpoint journal publishes the admitted record, and the reader retains that record across subsequent writes. No save-format migration is required for these changes.

The Linux X11 Gallery checks exercised older witnessed dating and ending entries as readable records, including version selection. The registered Scene passage still supports replay. The native Gallery checks covered 18 locale, scale and palette combinations. Current Contacts coverage also clicks a registered reply and observes its render acknowledgement before Save and fresh-process Load. The shipped week currently registers no optional Contacts messages. The suite supplies the registration and uses the game's actual owner.

At a3403274, the first-party runtime contains zero literal recursive duplicates, down from 579 at 8d5bce83. The earlier 992 total included shallow container updates and shallow Godot resource duplicates. The audit also checked dynamic-depth calls and hand-written recursive or serialization-based copies. Taking a Challenge board action no longer round-trips its board through JSON. Save9 numeric normalization reuses unchanged arrays and dictionaries, and allocates only ancestors of converted numeric values. Disk serialization, validation and hashing still serve their original purposes.

The checkpoint journal's focused suite now uses admitted Scene9 snapshots. Seven cases passed 257 assertions covering cursor order, refusal and retry, reset, restore, bounded history and proof expiry. The Shop rule and custody suites passed 318 assertions, including the repeatable batch quantity cap. The native controls retained existing accessibility checks. A matched Save9 admission comparison showed no reliable latency change.

At 7a2e1b9a all 397 remaining ordinary duplicate calls in 227 runtime GDScript files use the default shallow depth. The two historical native timeline recreation paths are gone from production. The default authored week passed 4,288 Create, 3,419 fresh-process Load and 320 replay assertions at a3403274. The final code checkout passed the independent rendered connected app journey again, 211 Create and 46 cold Load assertions. The editor import and a historical test process emitted Godot shutdown resource warnings. The connected game processes finished cleanly. No Windows export, full CI matrix or game-wide frame-rate benchmark ran in this batch.

## Did player startup change?

The Linux player reached the drawn, enabled New Account button sooner after the three cleanup PRs. A fresh profile took a median 2.247 seconds before and 1.969 seconds after. With the same returning profile those medians were 2.357 and 1.924 seconds. The later full bootstrap milestone improved from 4.741 to 3.778 seconds fresh and from 5.003 to 3.771 seconds returning. The title improved in 23 of 24 matched pairs and full readiness improved in all 24. This comparison measures the complete revision change, including retirement of calendar startup paths. It cannot assign individual milliseconds to deep-copy removal.

Compared revisions 8d5bce83 and ffbe2c8d using the identical `tests/manual/benchmark_player_startup.gd` script, Godot 4.6.3, a 1920×1080 X11 virtual display, Mesa software rendering, dummy audio and a 60 FPS cap. Both checkouts were imported before measurement. One unmeasured launch per revision warmed the environment. Each sample launched a new OS process with its own XDG data directory. Fresh directories started empty. Returning directories began as copies of the same profile created by a clean pre-change title launch. The OS file cache was warm. The probe uses engine elapsed time and waits for the rendering callback before recording title readiness.

Each pair used consecutive launches. Odd-numbered pairs ran the older build first and tested fresh before returning. Even-numbered pairs reversed both orders. The table gives engine milliseconds rounded to the nearest millisecond. Within each cell the older build comes first.

| Pair | Fresh title | Fresh fully ready | Returning title | Returning fully ready |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 2244 / 1879 | 4705 / 3652 | 2288 / 1879 | 5011 / 3727 |
| 2 | 2274 / 1857 | 4792 / 3702 | 2880 / 2602 | 5791 / 4566 |
| 3 | 2255 / 1985 | 4734 / 3911 | 2527 / 1779 | 4995 / 3549 |
| 4 | 2167 / 2026 | 4695 / 3864 | 2263 / 1863 | 4686 / 3684 |
| 5 | 2222 / 2094 | 4519 / 3933 | 2167 / 1870 | 4739 / 3787 |
| 6 | 2270 / 2023 | 5051 / 3744 | 2272 / 2042 | 5072 / 3782 |
| 7 | 2274 / 2106 | 4749 / 3961 | 2562 / 2464 | 5457 / 4558 |
| 8 | 2185 / 2196 | 4828 / 4092 | 2425 / 2347 | 5363 / 4351 |
| 9 | 2245 / 1841 | 4614 / 3630 | 2446 / 1825 | 4978 / 3760 |
| 10 | 2250 / 1831 | 4794 / 3555 | 2657 / 2265 | 5345 / 4061 |
| 11 | 2257 / 1954 | 4825 / 3763 | 2274 / 1916 | 4752 / 3759 |
| 12 | 2229 / 1922 | 4653 / 3793 | 2266 / 1932 | 4779 / 3730 |

## Shallow copies after the ownership review

The first-party player scripts at c7404e7f contained 397 shallow duplicate sites and zero recursive ones. At 6f00b531 the shallow count is 216, a reduction of 181 sites (46%). Every remaining call uses the default depth. A site counts once whether a player visits it zero times or thousands of times. The source count is reproducible with `git grep -oF '.duplicate(' 6f00b531 -- autoload scripts scenes | wc -l`.

| Owner | Remaining sites | Examples requiring an independent value |
| --- | ---: | --- |
| GameState and Scene rules | 60 | Pending transactions, editable receipts, and branch-specific state must preserve the current Run until a write commits. A Shop preview now builds a patch for only the fields the purchase changes. |
| Profile, controls and Contacts | 38 | Staging a new caption detaches history only when a reader holds an earlier version. A proposed binding retains its before and after mappings. |
| Narrative | 31 | Reading traversal, a fork that changes its own membership, and restore/rollback need separate destination values. Ordinary readers share published ledgers. |
| Save, identity and Challenge | 19 | In-progress board edits, issued receipts and recovery documents have different lifetimes. |
| Minesweeper and desktop | 14 | Mutating a candidate board, action history or deterministic retry pool must preserve the previous version or ordering. |
| UI, input, localization and catalogues | 51 | Theme, font and style edits can require independent Godot resources. Capturing and restoring a finished locale theme now reuse that theme. |
| Bootstrap, audio and lifecycle | 3 | A startup diagnostic can outlive a stage change, an audio rollback holds its selected players, and a fatal gate record reports different details from the audio warning. |

The catalogues and UI still expose accessible palette and font choices. Save and restore still preserve Shop quantities, currency and historical receipts. Replacing the remaining sites mechanically would give some consumers a writable alias or move the copy into another operation.

In a focused reading-fork comparison, seven alternating batches of 2,000 forks took a median 8.97 µs per fork before and 8.90 µs after. Board generation produced identical boards and receipts across 900 timed cases. The harness reused 300 numbered inputs at each of three settings (8×8 with 10 mines, 16×16 with 40 mines and 22×22 with 99 mines), varying the first reveal as well. Each setting also had an untimed warmup. The three difficulty tiers had median generation times of 383/388, 997/1,004 and 1,788/1,807 µs before/after. Neither check showed a speedup worth claiming. Repeated input polling improved only in a synthetic case with 50 reads per state. At one or ten reads the candidate was slightly slower.

### Rendered Linux launch comparison for the shallow-copy pass

Compared c7404e7f with 6f00b531 using the same title probe, fresh and returning profile setup, Godot 4.6.3, 60 FPS cap, X11 software renderer and dummy audio as the previous launch audit. Each batch began with an untimed launch per revision and then eight pairs per profile. The second batch reversed the initial revision and profile order. The table pools both batches (64 timed processes). Each improvement count compares two consecutive launches under the same profile condition.

| Profile and milestone | Before median (ms) | After median (ms) | Matched pairs faster after |
| --- | ---: | ---: | ---: |
| Fresh, usable title | 1,968 | 1,990 | 9/16 |
| Fresh, full startup | 3,757 | 3,966 | 4/16 |
| Returning, usable title | 2,001 | 1,919 | 10/16 |
| Returning, full startup | 3,866 | 3,773 | 11/16 |

Individual measurements in milliseconds are listed before/after.

| Batch / pair | Fresh title | Fresh fully ready | Returning title | Returning fully ready |
| ---: | ---: | ---: | ---: | ---: |
| 1 / 1 | 2031 / 2209 | 4060 / 4118 | 1908 / 2138 | 3677 / 4019 |
| 1 / 2 | 2191 / 2057 | 4021 / 4099 | 2009 / 1837 | 3901 / 3602 |
| 1 / 3 | 1923 / 2293 | 3824 / 4662 | 2203 / 1835 | 4193 / 3593 |
| 1 / 4 | 1928 / 2248 | 3652 / 4155 | 1858 / 2053 | 3828 / 3792 |
| 1 / 5 | 1936 / 2188 | 3805 / 4036 | 2141 / 1899 | 4041 / 3750 |
| 1 / 6 | 2022 / 1973 | 4236 / 3729 | 2070 / 1956 | 4080 / 3928 |
| 1 / 7 | 2058 / 1987 | 3958 / 3676 | 2022 / 1830 | 3838 / 3554 |
| 1 / 8 | 1983 / 1957 | 3755 / 3846 | 1783 / 1797 | 3556 / 3677 |
| 2 / 1 | 1893 / 1855 | 3699 / 3849 | 1968 / 1966 | 3882 / 3753 |
| 2 / 2 | 1981 / 1993 | 3754 / 3969 | 2120 / 1947 | 4009 / 3760 |
| 2 / 3 | 1956 / 1866 | 3758 / 3655 | 2095 / 1872 | 3882 / 3787 |
| 2 / 4 | 2280 / 1872 | 4293 / 3963 | 2036 / 1939 | 4015 / 3808 |
| 2 / 5 | 1950 / 1883 | 3744 / 3756 | 1956 / 2214 | 3697 / 4092 |
| 2 / 6 | 1792 / 2206 | 3675 / 4039 | 1993 / 2060 | 3851 / 3835 |
| 2 / 7 | 1889 / 2393 | 3622 / 4225 | 1871 / 1890 | 3644 / 3859 |
| 2 / 8 | 1994 / 1843 | 3738 / 3808 | 1847 / 1845 | 3590 / 3669 |

Full startup took a median 209 ms longer with fresh user data and 93 ms less with returning user data. These runs do not establish an overall launch improvement. Returning data included the previously generated shader cache.

Ten additional fresh-profile pairs recorded elapsed time at nine points in the same startup loader on both revisions. The largest median paired stage difference was 55 ms while waiting for runtime resources. The candidate completed that stage sooner in four of the ten pairs. The median paired difference for attaching the runtime owners was under 1 ms. These diagnostics do not identify a particular removed copy as the cause of the timing difference.

The rendered authored-week create, load and replay checks passed 3,822, 3,054 and 297 assertions respectively. The rendered Shop and Challenge checks passed 211 and 46. The test revision and the timed revision have identical production scripts and scenes.

To check the effect of checkout location, the uninstrumented revisions then swapped worktrees and reused the imported assets in each location. After one warmup per revision, eight alternating fresh-profile pairs gave median usable title times of 1,979/1,997 ms and full startup times of 3,827/3,884 ms (baseline/candidate). Each revision finished full startup sooner in four pairs. The original 209 ms gap did not repeat at the same size. Baseline still had the lower fresh-start median, and the measurements do not justify merging the batch for launch speed.

The subsequent transport-button change removes one additional UI copy (215 remaining on the combined branch). The button holds the original contact generations until none are still pressed. Re-pressing a released control gets a new generation.

## Whole-game ownership and timing follow-up

The baseline for this pass was master a4371301 (396 shallow sites and zero recursive sites). Site counts are static occurrences of `.duplicate(` in `autoload`, `scripts` and `scenes`. Godot still allocates values when a transaction produces a different state or a UI control needs its own editable resource.

The authored-week cross-process create, load and replay checks at revision 49dd11d7 passed 3,822, 3,054 and 297 assertions. They traversed 830 distinct English caption IDs in 28 entries on the default route. Shop and Challenge create/load passed 211 and 46 assertions. The two migrated art and audio suites passed 224 assertions. Both full authored-week exports produced identical hashes for all four shipped registration manifests.

| Linux measurement | Before | After | Work measured |
| --- | ---: | ---: | --- |
| Beginner first reveal | 271 µs | 142 µs | Matched board generation, 300 inputs per tier |
| Intermediate first reveal | 927 µs | 457 µs | Same |
| Expert first reveal | 2,610 µs | 1,448 µs | Same |
| Caption ledger for the default week | 38.23 ms | 12.35 ms | 830 recorded captions, 30 runs per implementation, excluding rendering |
| Settings warm reopen | 86.9 ms | 58.6 ms | Click to draw, 12 observations per version on software X11 |
| Settings first open | 311.9 ms | 322.3 ms | Three processes per version, overlapping ranges |

The 900 board cases are the same 300 input numbers at three board settings. The largest is 22 × 22 (484 cells). Generation and receipts matched. The current Scene keeps one published caption in its ledger, while the Profile records witnessed variants. On a 230 KB completed-week Profile, a changed preference write took about 254 ms. Its three editable dictionary shells took about 4.2 µs. Moving those shells alone cannot account for the time spent on persistence.

A prototype append-only journal retained all 830 captions at the end and showed no ledger timing advantage. Reusing the owned Scene frame and validated beat gave the measured improvement above. An additional scalar-only representation measured 12.06 ms for that same route, with overlapping timings.

### Rendered Linux launch follow-up

The existing title probe timed 32 processes per comparison on Godot 4.6.3, software X11, dummy audio, and a 60 FPS cap. Each comparison alternated both build and profile order, after one untimed launch per revision. The second comparison reversed the starting order and worktree locations. The two candidate revisions include different edits, so their samples are reported separately. Returning profiles were cloned from one warmed baseline profile for each comparison. Timings are milliseconds.

| Candidate | Data | Stage | Master median | Candidate median | Candidate faster pairs |
| --- | --- | --- | ---: | ---: | ---: |
| 85d21f72 | fresh | title | 2,440 | 2,203 | 7/8 |
| 85d21f72 | fresh | ready | 4,724 | 4,476 | 7/8 |
| 85d21f72 | returning | title | 2,230 | 2,131 | 6/8 |
| 85d21f72 | returning | ready | 4,425 | 4,293 | 4/8 |
| df6aec69 | fresh | title | 2,391 | 2,493 | 3/8 |
| df6aec69 | fresh | ready | 5,060 | 4,846 | 6/8 |
| df6aec69 | returning | title | 2,474 | 2,403 | 6/8 |
| df6aec69 | returning | ready | 5,027 | 4,793 | 7/8 |

### Compact Profile size and timing

The completed-week Profile contained 836 witnessed caption variants. Version 11 stores ordinary witnesses as an entry ID and a line ID. Rows for historical variants also carry their beat ID and original presentation signature. On open, the reader reconstructs each witness ID from the stored row and verifies the ordered IDs against a SHA-256 digest. The file is self-contained, including when the original dialogue changes. Empty ledgers retain the version 10 representation.

| Recorded Profile | Previous bytes | Compact bytes |
| --- | ---: | ---: |
| Fresh | 2,826 | 2,826 |
| Challenge | 4,554 | 3,399 |
| Completed week | 230,493 | 47,976 |

The Linux benchmark used Godot 4.6.3 and the game's JSON storage. Each paired run started fresh processes with isolated copies of the same recorded playthrough, alternating build order. Two warm-up pairs preceded ten timed pairs for each operation. A cold reopen measures the first ProfileManager open in the process with normal OS filesystem caching. The preference and flush timers include the filesystem transaction. After timing, the probe reopened the changed files and checked the expanded Profile and witness hashes.

On the first compact revision (ef22bdd1 versus 47917b8d), the fresh Profile's median changed-preference write was 4.70 ms versus 4.68 ms previously. The Challenge Profile's changed write fell from 4.92 to 4.58 ms, while its repeated-value write rose from 3.79 to 4.25 ms. The largest gains came from the completed week.

Existing valid version 10 files remain byte-identical on open. Their next normal write with a nonempty witness ledger creates a compact file and preserves the previous file as a backup. A version 10-only build cannot open the new format. The older Day 2 archive used for recovery comparison lacked two fields already required by both builds. Both refused it and preserved the ten original files. Current-format checks included an interrupted Day 4 playthrough, a fresh process opening Gallery and Settings after the ending, and exact reconstruction of all 836 witnesses.

The final completed-week comparison used revisions 47917b8d and 351e35bb. The latter also reuses witness IDs already verified during decoding while the exact ledger remains immutable. Each cell gives median milliseconds with the middle half of observations in brackets.

| Completed-week operation | Previous | Compact |
| --- | ---: | ---: |
| First Profile reopen | 172.22 [150.48, 319.72] | 88.20 [81.83, 99.00] |
| Write repeated preference | 138.19 [121.05, 222.64] | 26.40 [22.82, 27.72] |
| Write changed preference | 246.33 [199.30, 301.84] | 31.80 [30.57, 41.42] |
| Stage 21 captions | 2.13 [1.91, 2.36] | 2.03 [1.85, 2.36] |
| Flush those 21 captions to disk | 175.43 [156.68, 205.96] | 79.22 [70.07, 94.43] |

The full-game launch timings above used earlier builds. This compact-format comparison isolates Profile work.

### Scene ownership after the compact Profile

The base was 89f271b5. The first published candidate, 5e3ccd2d, reduced explicit shallow copies in first-party Godot scripts from 130 to 61. The count includes each call occurrence under `autoload/`, `scripts/` and `scenes/`. Tests and retained diagnostic fixtures are outside it. Independent state still has a cost when it is assembled from fields, merged, or constructed by the engine.

| Linux Godot 4.6.3 operation | Before | Candidate | Measurement scope |
| --- | ---: | ---: | --- |
| Repeat a persisted preference, completed-week Profile | 20.87 ms | 0.083 ms | Median physical Profile operation with 836 witnesses. Dirty history, silent restore and v10 migration still write when required. |
| Validate journaled New Run Profile material | 136.38 ms | 104.13 ms | Ten interleaved pairs validating the same old and new documents, assignment, outgoing bytes and hash. |
| Registered transition from a control to its caption | 300.3 µs | 61.0 µs | Thirty alternating batches of 60 plan, projection and fork operations. Fresh-process native create and restore also passed. |
| Open 24 mounted Contacts threads | 1.61 s | 0.57 s | Four alternating fresh process pairs with 12 message rows per thread. Excludes frame drawing. |
| Open and close four desktop apps, capture and restore | 25.39 ms | 19.79 ms | Median of 12 alternating rounds of 400 sequences. Checks cache membership, earlier capture and restore order. |
| Prepare audio arrival for all 92 shipped entries | 4.40 ms | 3.92 ms | Median of 12 alternating warm rounds. Matched the complete resulting plan at each entry. The separate tight audio-resolver benchmark had overlapping quartiles. |
| Generate boards across 900 seeded first reveals | 234 / 428 / 917 µs | 231 / 426 / 906 µs | Median normal generation by board size, 300 matched seeds per size. Results and RNG state matched. |
| Validate a saved Contacts conversation with three receipts | 2.874 ms | 1.408 ms | Ten retained rounds, 30 domain validations per round. |
| Advance the issuer after an allocation read | 163 µs | 33 µs | Three paired processes over an actual seven-day issuer with 80 receipts. Flushed and reopened each file. |

Full launch was measured separately at intermediate revision 6c519044. Each build ran eight fresh-profile and eight returning-profile launches on software X11, at 60 FPS with dummy audio. Build order alternated within pairs. Both builds used the same 2,826-byte returning Profile and warmed shader cache. The median paired change in full readiness was +88 ms fresh and −53 ms returning. The middle half of paired differences crossed zero for both readiness and first title draw in both conditions. These measurements do not establish a launch-speed improvement.

The runtime retains saved data created by the retired producers. The compatibility checks cover an archived Gallery/Profile, current title creation and fresh-process Load, captured Contacts and Shop transactions, and interrupted loads with original autosave and issuer hashes. [Retired runtime writers](../../../retired-features/calendar-profile-and-round-writers.md)

The integrated follow-up removed two more sites, leaving 59 explicit shallow calls and zero explicit deep calls. On a Linux player file with 125 receipts, preparing and committing the next Scene day fell from a median 6.708 ms to 3.880 ms over ten alternating pairs. Both implementations wrote the same 57,195 bytes and reopened each other's file. Gallery acknowledgment of the last of 1,666 registered captions fell from 51.21 to 4.97 ms on first write and from 44.17 to 0.063 ms on repeat across eight matched samples. Both improvements remove work from a real player operation. Two copies retained in the issuer preserve old diagnostic snapshots across writes. The normal startup and day-advance paths no longer request those snapshots.

### Standalone Profile v12

The recorded week includes 836 visited lines. Each line also has a witness for its ordinary caption. In version 12, the file stores the line ID once. The decoder derives the owner and beat from that ID and restores the recorded default revision. A shorter list identifies either the lines with ordinary witnesses or the exceptions, in visit order. Unusual owners, revisions and additional variants are stored explicitly. These rules work offline after the installed story changes.

The runtime keeps the visit order and verifies a digest of the complete set of exact witness IDs. It can still read v10 and v11. An empty witness ledger keeps its v10 representation. A nonempty ledger uses v12 on the next physical Profile write. A v11-only build cannot load v12. Recovery still uses the original bytes of any in-flight transaction.

The compatibility checks included a visited-only line, two variants on the same line, a historical-only line, and older slots reopened after later discoveries. Separate processes resumed interrupted writes on both sides of Profile publication. An additional probe started from a completed-week v12 file, applied the exact v10 bytes required by an existing New Run journal, then returned to v12 on a preference change. All 836 witnesses and the journaled assignment survived.

| Linux physical Profile operation | Previous v11 | v12 |
| --- | ---: | ---: |
| Completed-week file with 836 witnesses | 47,976 B | 20,058 B |
| First open of that file in a fresh process | 54.699 ms | 37.805 ms |
| Change and persist one preference | 21.812 ms | 14.316 ms |
| Flush 21 staged captions | 49.237 ms | 40.110 ms |
| Small Challenge file with 5 witnesses | 3,399 B | 3,108 B |
| Change and persist one preference in that file | 4.773 ms | 4.763 ms |

Godot 4.6.3 ran both versions on Linux with local filesystem storage and alternating build order. Medians use five measured pairs following two warm-up pairs. The timing includes the real filesystem transaction. Repeating an already saved preference skipped the disk write in both builds (89 and 94 µs on the completed week). An independent JSON comparison reconstructed all witness hashes and matched every logical field in 32 pairs of files. This benchmark measured Profile operations only. [Individual samples in microseconds](profile-v12-timings.tsv)

### Playable control and calendar event review

Master b1ec1d5d had 59 explicit shallow-copy calls. Removing creation of version 1 event envelopes from live dispatch leaves 58. Historical notification receipts still reproduce their original canonical bytes. On the current Day 1 marker, timing distributions for the old and new event port overlapped across 2,600 calls per build.

A separate matched comparison traced the handoff from a line of dialogue to a playable control. Both input and destination already had a checked reading shape. Checking that the live position belongs to the registered programme reduced median installation time from 637.5 to 420 microseconds in 40 matched pairs. The saved-file path retains full shape validation. In a separate three-way comparison the field-by-field replacement for the shallow snapshot measured 399 microseconds and the simpler snapshot measured 403 microseconds. The simpler implementation retains the earlier values while callbacks run.
