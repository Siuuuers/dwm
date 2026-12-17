# Unused runtime paths

The prior implementations are available at `cf188a1`. This pass traced code, scenes, resource UIDs, registrations, saved fields and test callers.

| Removed code | Former purpose and retained owner |
| --- | --- |
| BoxMeter, ChatBubble, ContactBox, DialogueBox, IconButton, SaveSlotRow, and the challenge-panel scene wrapper | Six standalone widgets had no mounted scene. ApplicationBootstrap creates the live challenge panel directly from its script. |
| NotesCatalogProjection and FriendData | Built catalog rows without a runtime consumer. The shop still handles saved purchases, and Contacts still uses the domain roster. |
| Solo test-marker dispatch and restore prototypes | Drove a test-configured marker document. Authored scene events use the scene marker and checkpoint owners. |
| Legacy GameState scene-event commit | Registration requires a Scene run, and Scene runs dispatch to their own event writer. The earlier non-Scene writer could never receive a registered event. |
| Day 7 prelude owner and unused dating playback hooks | Earlier wiring for invitation presentation and playback. Replay still mounts the prelude surface. Existing saved attempts, day transitions and their receipts have live owners. |
| Desktop notification callbacks and schedule-departure configuration | The completion path persists the notification intent. The discarded subscribers were never installed. |
| Unused GameState accessors and queue commands | Projected stats, updated now-unused date queues or exposed generic flags and save summaries. Existing save fields still serialize and restore. |
| UI layout adapters, settings queries and listening-reminder timer | The mounted panels own layout and input. Settings reads the profile and presents its localized listening-comfort note. |
| Save and route helpers, timeline lookups, extra snapshot builder and profile flag | The Title starts a prepared scene run. SaveManager still restores the selected checkpoint, and ProfileManager initializes the persisted profile. |

The ordinary Day 7 passage completes at its registered final caption on the scene route. The retained completed-scene remap test covers saved completion, and the connected passage tests cover save, restart and Gallery replay. The retired test expected a separate ending host for a scene snapshot.

## Scene scrollback

At `2aa1712`, only tests called the reading session’s raw-ledger caption-memory projection. It filtered publications by occurrence and reconstructed their text. The displayed scrollback and History already follow the encountered checkpoint sections through the authored programme. Scene playback keeps the current publication for exact Load and continuation. Both removed projection functions produced transient display rows.

## Live effect and variable backup

GameState previously copied gameplay, contacts, scene progress and transaction history before applying an effect or variable. Both commands now validate their inputs before changing state. Their private backup and restore methods had no remaining runtime callers and wrote no save fields. The run restore participant still owns Load and its compensation.

## Active plan reversal

At `92d5a12`, only tests called RunLifecycle.rollback_active_plan. GameState reads the active plan through capture_active_plan and the restore participant installs saved lifecycle state during Load. Neither operation uses a separate plan reversal.

## Dialogic preference backup

Only tests called DialogicPreferenceAdapter.capture_state, rollback_silent and finalize. Those methods kept a second copy of the reading preference plan. DialogicBridge already retains the applied Profile plan and reapplies it when Dialogic clears its native settings. The removed methods wrote no save or Profile fields.

## Desktop and shop reversal commands

Only tests requested reversal from DesktopCausalSequencePort, DesktopBoardFatePort and MinesweeperShopPurchaseParticipant. The sequence port’s reservation backup and the board port’s capture-hash generations existed solely for those commands. Desktop departure still reads the current board. Admission and shop recovery use their recorded transaction and checkpoint to finish an interrupted operation. Shop confirmation retains its lease-release path, and pricing reads current economy and consequence facts. The removed commands and private bookkeeping wrote no save fields.

## Minesweeper generator manifest snapshots

Only cache tests requested full copies of the generator budget and certified fallback manifests. Those tests now load the same private caches used for board generation. Public board replay checks that mutating a returned layout leaves the certified fallback intact. Both manifest validators return the validation result directly.

## Minesweeper rules sheet

Only the rules sheet called MinesweeperSheetCopy.get_copy. It now reads its localized text and examples directly from the constant table. The selected language and displayed rules use the same entries.

## Minesweeper schema results

Board and spec callers now use check_board and check_spec to validate the values they already hold. The former validate_board and validate_spec wrappers returned whole copies after the same checks. The generator kernel has a separate validate_spec method covered by its hardware calibration.

## Editable Minesweeper shell query

First reveal and flag commands read shared shell flags and action history through `DesktopBoardState.read_shell()`. The former `shell_state()` copied that history for each lookup. Callers that need to edit a board still own the result of `capture()`.


## Minesweeper preparation and Windows budget provenance

Only tests called MinesweeperBoardGenerator.validate_prepared to revalidate an already certified search. The game checks preparation fields and transitions in MinesweeperPreparationState.check and check_advance. Current callers can use those checks directly. The retired validate and advance wrappers copied the checked preparation.

The checked-in Windows benchmark records the reducer, generator kernel and verifier source hashes that produced its operation budgets. The benchmark tool still records those hashes when a new calibration is made. The game checks the exact RNG, difficulty manifest, fallback manifest and budget schema used by that calibration. Ordinary code edits can reuse the budgets. Changes to the search algorithm, operation accounting or target hardware require a fresh calibration before making a performance claim.

## Dismissed Minesweeper inspection

The board-fate port uses `project_dismissed_inspection()` to clear the board slots and retain the existing receipt history. Its public command result already owns a separate editable copy. This replaces the extra detached `dismissed_inspection_snapshot()` between those two steps.

## Round recovery success receipts

Desktop consequence recovery already holds the action receipt when it commits a Minesweeper round. The commit now reports success directly and retains the validator-owned receipt for retry comparisons. The former success envelope returned two editable receipts that the game discarded.

## Previous development builds

Profile initialization adopts the current document validated by storage. Earlier Profile schema upgrades, standalone input-binding imports, the old Run-to-Profile patch and startup repair of an earlier Dark-mode writer are retired. Current ending completion grants Dark mode when the discoveries qualify. Load keeps the current Profile, including Global reading history. New Account prepares its current Profile candidate through the same participant API as the other restore owners.

Minesweeper certification clears flags before it publishes a required first reveal. Loading and revealing that cell use the saved board directly. Dating Challenge no longer accepts the retired v2 board record or its scoring calculation. Backup and Quick Load no longer render the retired day-slot label.

Save9 and Run9 use the current writer's fields. Opening a checkpoint no longer converts an older development layout or supplies a missing physical slot. Dialogue content revisions still use the game's checkpoint fallback. Minesweeper records each new move in its saved form and shares the read-only entries between successive boards.

## Final passage Load

Current Run9 saves store the final passage as an ordinary reading checkpoint. Its line and held control use the same native restore path as earlier passages. The retired Scene ending-plan loader required an `ending_plan` lifecycle field that current Run9 admission excludes. Gallery replay and ordinary ending playback have their own entry points.

## Unconfigured dialogue ports

The signal and playback completion port stubs only returned an unconfigured error. The dialogue bridge already reports a missing owner at each call site. Configured owners continue to receive their signal or completion directly.

## Calendar pair draw adapter

The retired schedule and hospital adapter imported an earlier calendar form or selected one when a counted pair encounter began. Current Scene runs receive their assignment from Profile during New Run. The pair draw domain rules still validate stored Profile receipts.

## Settings presentation

Pause uses the Settings palette registry. Both previously contained the same 16 palettes. The Settings audio sheet owns its five listening-comfort translations directly.

The Phase 2R desktop handoff still uses its four-row Logout policy. Its generator now owns that script under tools. The Computer desktop continues to use its live confirmation and session-exit code.

The calendar desktop consequence, departure and shop transaction adapters now live under `tests/support/retained`. Retained checks use them to drive the issuer, board state, checkpoint participants and storage refusal cases. The current game uses the Scene contact, shop and round publication owners; it never wires those calendar adapters.

MinesweeperSheetCopy was folded into MinesweeperChromeCopy. The action dock,
status register and information sheet read the same localized Rules and
Assignments labels. The information sheet still owns its layout and input.

ControlsBindingRules now prepares imports with the same slot checks used for rebinding. The settings import review and the importer share ControlsActionRegistry’s list of transferable actions.

GalleryTheme and Day7PreludeSurface now obtain their font and Gallery sizes
from UiTypography. GalleryTypography’s baseline and line-height tables had
only test callers. The Gallery tests measure those metrics on the selected font.

GalleryTheme now owns its custom button StyleBox. It was the only caller of GalleryActionStyle.

The Minesweeper dock uses its action button in toggle mode for Flag. It owns the flag glyph and fixed icon height formerly supplied by MinesweeperFlagButton.

The former calendar bootstrap opened the Hospital completion retry dialog. The current Hospital scene has no caller for that dialog. Reading and Settings still use WitnessedTransportRecovery, and Ending uses its own completion message.

SceneArtHoldSurface intercepted return-only timelines to show a separate illustration and Continue button. The bridge now starts those timelines directly, including Gallery replay. Authored dialogue still presents scene art through WitnessedArtLayer.

## Domain constants

The Scene snapshot validator uses its Scene key lists directly. The checkpoint journal owns line retention. The Hospital plan validates its completed history records, and the desktop consequence owner checks recovery transitions by stage. Seven unused constants in these owners and the Scene event contract duplicated or described those rules. They had no callers and contributed no saved members.

The shop registry also dropped its unused schema path constant. Tooling still checks the published shop schema directly.

## Profile witness lookup

The unused receipt-map getter exposed a copy of the Profile’s pair-form witness ledger. Profile snapshots still carry those receipts across reloads, and the presentation code reads witnessed forms through its existing lookup.

## Empty visual registry

The provisional visual registry shipped empty. Its validation and fallback resolver served only fabricated test records. The game loads art from `data/manifests/art_placements.json`, and ArtManifest resolves saved checkpoint and overlay references through that catalogue. No save field used the provisional registry.

EndingScene previously stored a deep copy of the last playback failure for a timeout log in the seven-day test. The test reports the adapter phase, actual line and save activation when it times out. The recovery panel continues to offer Retry from the pending ending command or completion receipt.

## Calendar schedule recovery preparation

Only the desktop consequence unit fixture still constructed new calendar schedule handoffs. The Scene game owns day changes through scene transitions. DesktopConsequenceState still restores historical schedule records and verifies their recovery payload. The retained ordinal check starts from a saved, admitted schedule record and checks its next checkpoint.

## Presentation signature role lookup

At `2d3ec6cc`, only `PresentationSignature.signature_id` called `schema_for_role`. It compares the declared schema and reads field types. The private field lookup now supplies those types directly. Signature bytes and saved fields retain their existing format.

## Generic scene jump

At `0695f77a`, no production script, authored timeline or scene called `SceneRouter.goto_scene_id`. It could overwrite GameState route context before changing scene. Title actions and Scene restore have their own entry points. The title-shell fixture now checks that the title stays mounted.

## Terminal Run snapshot projection

The Run9 reader admits the Scene route with an ordinary passage lifecycle. The writer now rejects an ending route or ending plan before projecting a snapshot. Projecting the terminal source reading and copying that plan could only produce a snapshot the reader would refuse.

## Separate ending playback

The authored week finishes inside the current Scene passage. Its Finish records Gallery discovery, completes the Run, and returns to title. The separate ending route started an ordered playback plan and used a second player, recovery screen and checkpoint writer. The owner retired that player on 2026-11-29. Its scene, port, bootstrap wiring, fixture-specific checks and accessibility probe can be recovered from [the preceding master tree](https://github.com/Siuuuers/dwm/tree/0695f77a3f58c7983bbc1b0f7a23962edd944aa7). Current passage coverage lives in the connected create, Load and Gallery replay checks.

Pause and Load no longer prepare an Ending player or reconstruct its ordered frames. Run9 reads its single Scene frame from the saved occurrence, entry and reading ledger. This removes the separate frozen ending seed, admission-ledger reconstruction, and issuer binding that authenticated that reconstruction. Current Scene registration, issuer checks and the ordinary passage completion path retain their owners.

Backup capture now requires the playing lifecycle. The retired ending player was the only producer of an ending-route capture with an ending lifecycle. Saves during the final passage use ordinary Scene caption or control checkpoints.

## Accessibility tree walks

At `9855403`, only a unit fixture invoked the tree-wide font scale, contrast, target size and reduced-motion methods. The font, contrast and motion walks wrote node metadata with no game readers. The target-size walk was the only game-code caller of its size query. The mounted Minesweeper panel reads its profile preferences when applying fonts, contrast and target sizes. DialogicBridge reads reduced motion from AccessibilityManager when starting a Scene transition. These walks wrote no profile or save fields.

## Minesweeper round start time

The transient app-round marker records the context and difficulty. Its former wall-clock field had no consumer in the game, and the save whitelist already excluded the entire marker. The board owns its seeded layout and moves. SaveManager records the slot timestamp separately.

## Contacts row presentation metadata

At `8d508b7b`, ContactsPanel stored a second frozen presentation on each message margin. Only the Contacts fixture read that metadata. The panel validates the presentation on admission and displays the projected locale strings. Contacts keeps the frozen context used on reopening or restoring a message.

## Day 7 follow-up cards

The calendar prototype projected a second list of localized invitation cards and derived timeline entry IDs for their acknowledgement. At `8d5bce83` the card builder had only fixture callers. The authored Day 7 passage uses Scene playback. The retained calendar guard queries unread follow-ups directly. Neither the card projection nor the entry-ID lookup wrote save fields.

## Calendar Minesweeper round coordinator

Only the retired calendar simulator used its begin, complete and active-round facade. Bootstrap now connects the Scene board and its reward owner directly at readiness. The coordinator, calendar adapters and dedicated lock fixtures were removed. The board-to-Contacts integration now commits directly through the shared reward port. This retirement changes no persisted fields.

## Calendar commands and unused projections

The current Scene starts its day through Scene admission and restores Contacts and Shop through their Scene owners. The calendar Hospital presentation request, Day 7 follow-up writer and paused main-desktop backup admission had no callers in those paths. The backup controller still captures the current Scene, validates the selected slot and delegates the write to SaveManager. The removed methods introduced no on-disk fields. Schedule tooling checks the manifest directly, while runtime users read registered action records. The unused mutable registry snapshot and AudioManifest catalogue wrapper had no gameplay callers.

## Calendar dating challenge effects

The current story opens Scene Challenge through a registered playable command. Run snapshots accept only version 4 physical records. Removed the older calendar begin, settlement, provisional relationship effect and timeline completion paths. Scene Challenge keeps its board, checkpoint retries, selected-load restoration and registered outcome targets. Profile ledger tests still cover their saved records independently.

### Profile Dating attempt writes

Scene Challenge stores each board action in its Run. The old calendar physical owner was the last caller that prepared and committed global Dating attempts to Profile. Its writers, branch continuation builders and Profile-ahead restart probe retired with that owner. Profile still validates both archived record formats and retains their history across preference changes, Gallery reset and restart. The archived ledger fixture was produced by the retiring writer. Connected optional Challenge journeys now save the visible checkpoint and verify the selected board and outcome in a fresh process.

## Calendar day resolution and run restoration

New Run and Load install Save9 Scene identity, and compensation accepts the exact pristine lifecycle captured before installation. Slot inspection reads the format and display metadata before deciding availability. None of those paths executes the old Schedule day stages, hospital plans, ending playback stages, or calendar continuation remapper. The calendar stage executor and lifecycle restore validators were removed. Isolated historical dialogue and hospital fixtures still exercise their own reader and condition rules under test support.

The standalone calendar startup, Hospital retry, seven-day Schedule and dating-reload probes depended on entering the former main desktop. The calendar checkout also contained the corresponding Minesweeper latency, synthetic history and manual-save witness performance drivers. Their scripts and original results remain available in Git at ce66c439. The current authored-week, connected Challenge, Shop, Gallery and real Save9 journeys run on Scene. The Linux process/capture helpers still serve the timed-hold probe, and the isolated New Account animation probe retains its own title startup check.

## Calendar Contacts and board rewards

The production title routes New and Load into Scene. Save9 accepts `scene` as its route and Settings runs inside its host. The former `main` desktop, calendar invitation buttons, Minesweeper-to-invitation delivery, and Day 7 follow-up writers had no player entry. Scene owns Contacts message, read and reply receipts. A successful command publishes its frozen state and shares its unchanged message history with the next version.

The shipped story registration currently declares zero Contacts messages and zero replies. The registered-content interface accepts authored definitions. Its connected fixture selects one message and one reply, clicks both in the production desktop, waits for the displayed reply to commit, then saves and reloads the outgoing message in a fresh process.

GameState settles terminal board rewards from the same board it uses for Scene day renewal. The removed reward port previously cloned GameState and scanned Contacts for calendar offers. Historical reader fixtures still recognize the former signed Sylvia source receipt and its Hospital witness. The archived Sylvia fixture was captured from those former writers with the historical test issuer.

The Scene writes checkpoints through SaveManager. The retired calendar consequence checkpoint backend and its transaction tests exercised the former main desktop. Current Save9 restoration still accepts and validates older pending and outbox records, including their payload hashes. The board and consequence owners publish those restored records read-only.

## Older witnessed Gallery entries

The Gallery still reads witnessed dating and ending entries from Profile, including their version and presentation metadata. Opening an older entry shows its record. Its former Dialogic playback and transport have been retired. The current authored Scene passage has its own registered replay and still opens from Gallery. The change preserves the stored Profile evidence and Save9 slot bytes.

### Profile writes and calendar delivery, 2026-11-30

The Scene New Run transaction writes pair assignments. Ending completion writes
witnessed pair forms. Removed the independent calendar-era pair draw and
witness commands, whose remaining calls came from tests. Existing Profile
receipts still load and participate in assignment and ending checks.

Live reading stages caption history and flushes it at the checkpoint. Replay and
skip can still mark a single caption. The standalone batch merge and its
private storage fixtures had no game caller.

Scene contact definitions own current message delivery. Removed the unused
DataCatalog calendar order and invitation-list queries. Historical Dating
attempt validation still checks solo and group dates through SevenDayCalendar.

The calendar Gallery start-failure suite depended on the retired physical replay runtime and could no longer load its fixture. Historical dating and ending entries are records. The current bounded Scene passage replay still has Gallery owner, version-register and fresh-process ending-replay coverage.

## Desktop issuer schema path

At `2ec992360`, the issuer root store validated saved documents against its embedded schema. No runtime code opened the external schema through the path constant. The Windows pack now omits that tooling copy. The repository retains it for the identity boundary checks and a test compares every validation rule with the embedded schema. The saved root document, version, and receipt checks are unchanged.
