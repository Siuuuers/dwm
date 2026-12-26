# DWM runtime systems

This review covers 44 systems in the Windows game project. It assigns all 230 first-party GDScript files in `autoload/`, `scenes/` and `scripts/` to one primary responsibility each. The 19 scene files use those owners. Vendor code, authored content, the transition shader and native output are dependencies. Editor tools, prototypes, tests and build automation are outside the game inventory.

## What can be repeated

Given the same Run, Profile, identity counters, story registration, board streams and ordered accepted commands, expect the same gameplay decisions. Starting from two fresh installations does not supply the same identity state. Comparing every pixel, object ID, audio sample or save timestamp would measure other inputs too.

| Result | Systems | What to supply |
| --- | ---: | --- |
| Rules | 14 | The same state, content and ordered commands |
| Seeded | 2 | Also supply the stream identity, nonce and any saved search state |
| Input | 19 | Also supply relevant time, focus, geometry, callbacks or device events |
| External | 8 | The host supplies part of the result. Test the response with controlled inputs |
| Retained | 1 | Earlier or excluded paths grouped separately from active play |

**Focused** means the rule can be changed and tested locally. **Coordinated** means a change touches multiple owners or durable records. These are maintenance judgments based on dependencies. A coordinated system can still be deterministic. No system was found to require wholesale deletion.

The highest maintenance costs are in dialogue, Run progression and saves. `DialogicBridge`, `GameState` and `SaveManager` each combine several responsibilities. Their shared work includes caption identity, recovery and applying rewards once. Splitting all three without a failing behavior to fix would risk changing the order of those operations. Keep the current data contracts and test both sides when changing them.

## System inventory

| System | Result | Maintenance | Reason or constraint |
| --- | --- | --- | --- |
| Startup and title | Input | Coordinated | The greeting uses the number of witnessed caption variants. Resource readiness and the first visible frame depend on the machine. |
| Session routing and exit | Input | Coordinated | Route guards check the current scene, focus and live session. Runtime instance IDs must stay local to this process. |
| Run progression and effects | Rules | Coordinated | Run identity, day, active scene and ordered commands drive transitions. GameState joins several owners, so a change can affect saves and rewards. |
| Event and choice rules | Rules | Coordinated | Ordinals, predecessor links and registered choices determine the next event. Changing the contract also changes what can be loaded. |
| Scene presentation and thought options | Input | Coordinated | The pending marker controls the offer. Polling now keeps the fraction of time beyond each interval. Drawing and focus still require a frame. |
| Story compilation and registration | Rules | Coordinated | Installed entries, timelines and target IDs define available branches. Changing IDs can affect existing checkpoints. |
| Dialogue playback | Input | Coordinated | The adapter and bridge bind authored lines to the active session. Native callbacks and presentation readiness vary by frame. |
| Reading progress and History | Rules | Coordinated | The ordered caption ledger, reading position and frozen contexts define traversal. Save recovery shares these IDs. |
| Caption display and self-talk | Input | Coordinated | Text, locale and preferences fix content. Font measurements, viewport and accessibility callbacks affect presentation. |
| Auto and Day 7 cards | Input | Focused | Both use the same delay table and elapsed-time comparison. Only eligible time counts. A blocked input or incomplete draw must still wait. |
| Skip and reading controls | Input | Focused | Skip checks eligibility per frame. Pointer releases now check travel even with no intermediate motion. A missed frame can delay delivery. |
| Accessibility and system speech | External | Coordinated | The game can request speech and expose actions. Installed voices, assistive clients and completion callbacks belong to the OS. |
| Input, bindings and capture | Input | Coordinated | The same ordered contact generations, bindings and focus state produce the same accepted actions. The OS can coalesce or cancel events. |
| Pause and resume | Input | Coordinated | Pause retains a source and suspends participants. Focus changes, pending writes and native callbacks must be observed before resume. |
| Mutation gate and diagnostics | Rules | Focused | Ownership and transaction order determine admission. Diagnostic details describe the supplied failure. |
| Desktop application rules | Rules | Focused | Registered app IDs, current host state and session identity determine permitted operations. |
| Desktop layout and navigation | Input | Coordinated | Viewport, focus and pointer events determine layout and navigation. Confirmation and navigation reject displaced touch releases. Delivery dots and fade use elapsed time. |
| Local desktop clock | External | Focused | The clock deliberately shows local time. The reader can be replaced in tests. It does not advance the story day. |
| Contacts and invitations | Rules | Focused | Authored reply IDs are ordered and validated. Message sequences, read watermarks and receipts control choices and duplicate replies. |
| Contacts interface | Input | Focused | Tap and hold use the observed contact and elapsed time. A displaced release no longer marks a thread read when drag packets are absent. |
| Board generation and verification | Seeded | Focused | The stream ID, nonce, forced cell and specification define the candidate sequence. Search slices change completion time. Save the frontier to resume. |
| Board moves and scoring | Rules | Focused | One reducer handles live and reloaded moves. Chords choose the lowest mine index. Scoring reads the resulting board and action history. |
| Rounds, assignments and rewards | Rules | Coordinated | Identity and revision checks protect the round. Settlement also touches consequences and publication receipts, so retries need joint coverage. |
| Challenge play and outcomes | Seeded | Coordinated | Stored board streams determine dispositions. Attempt state, registered outcomes and the final board determine closure. The Profile also retains attempt evidence. |
| Board interface and preferences | Input | Focused | Zoom, view geometry, held inputs and foreground eligibility affect the selected cell. Gameplay receives an accepted cell command. |
| Shop and purchase rules | Rules | Coordinated | Item IDs, quantities, prior purchases and funds determine the result. A durable purchase must agree with the scene checkpoint. |
| Shop interface | Input | Focused | The catalogue and current eligibility determine offers. Confirmation, scrolling and page size depend on input and display. |
| Gallery, replay and library | Input | Coordinated | Profile discoveries and explicit chronology determine records. Replay requires the matching installed passage. Art readiness and scrolling vary. |
| Profile, discoveries and witnesses | Rules | Coordinated | Profile revision, visited captions, receipts and preferences determine candidate changes. This owner spans several features and persists beyond a Run. |
| Save slots and checkpoints | External | Coordinated | Gameplay snapshots use ordered data. Save time and UTC offset must reflect the real clock. Disk success cannot be predetermined. |
| Load, recovery and rollback | Input | Coordinated | The selected bytes, installed content and participant responses determine restore. An unavailable route or device can refuse activation. |
| Backup and quick actions | Input | Coordinated | Quick checks now start with each request and keep interval remainders. Pending confirmation still rechecks the live source and slot. |
| Installation and identity allocation | External | Focused | A fresh random namespace prevents separate installations from issuing matching IDs. Within a saved namespace the issuer advances explicit counters. |
| Continuation and publication | Rules | Coordinated | Stored allocation and publication receipts identify completed operations. Recovery must honor recorded progress across files. |
| Filesystem and replacement | External | Focused | Reads, writes, renames and deletes depend on permissions and storage. Failures must remain visible to callers. |
| Serialization and validation | Rules | Focused | Strict parsing and sorted canonical object keys preserve the distinction between object order and ordered lists. |
| Settings and reset | Input | Coordinated | Validated preferences drive the proposed change. Applying it involves output devices and Profile persistence, which can refuse it. |
| Localization and typography | Input | Focused | The same catalogues, locale and font preferences select the same text. Platform shaping and viewport size can change the line breaks. |
| Art, palette and transitions | Input | Focused | Manifest keys, week and palette determine the requested assets and tint. Texture loading and pixels depend on the renderer. |
| Audio playback | External | Coordinated | Authored cues select tracks. Device latency, playback completion, suspension and speech ducking depend on audio services. |
| Window mode and display | External | Focused | The game requests a mode. The OS, monitor and window manager decide the final geometry and focus. |
| Data catalogues | Rules | Focused | The installed resource set defines the lookup tables. A different content version is a different input. |
| Performance observation | External | Focused | Profiling reads elapsed machine time. Replacing measured time with a constant would hide performance changes. |
| Retained assignment and earlier rules | Retained | Coordinated | Current New Run uses the authored starting entry. Older draw validation, schedule and ending code is retained for compatibility or excluded from export. Removing it needs a separate caller and data review. |

## Changes and checks

- Startup chooses one of four existing localized prompts by the number of witnessed caption variants modulo four. It writes no new state. Clearing visited history can change the prompt.
- Auto and Day 7 now share 1, 2 and 4 second presets. The deadline comparison tolerates half a nanosecond of floating-point residue. Recurring checks keep the unused part of each interval. They check the latest state once per frame and never replay missed inputs.
- Timed tests exercised 30, 60 and 144 Hz. Before the change, four regression tests failed across Auto, Day 7, status validation and delivery. They passed after the change. A separate rendered test checked Day 7 layout.
- Contacts, transport buttons, captions, Day 7, desktop navigation and confirmations check the release location even if no intermediate motion arrived. A device cannot report a path it never sampled. The game still cancels observed drags under each control's existing rules.
- Title and desktop use one clock reader and localized availability labels. Desktop accepts minute-only fixtures. The title requires explicit seconds. Neither clock supplies story time.
- The board rebuild in this PR matched 13,536 serialized move results against the base. The current story registration graph reaches 92 entries and contains 38,416,000 decision sequences. The graph count includes theoretical Challenge outcomes. It does not represent that many playthroughs.

## How to review the evidence

Run the existing [source scanner](evidence/2026-11-29-gameplay-determinism/inventory.py) on the revision being reviewed and run the [route counter](evidence/2026-11-29-gameplay-determinism/authored_routes.py) on its checkout.

```sh
dir=docs/agent/evidence/2026-11-29-gameplay-determinism
python3 "$dir/inventory.py" HEAD --sites
python3 "$dir/authored_routes.py"
```

Review matches in context. Godot object IDs guard ownership. Timing probes measure performance. Dialogic has random text and typing-sound options, but the registered Day 1–7 timelines contain no random text selector or random variable draw. The installation namespace is the only direct first-party request for fresh random bytes found here. The scanner cannot prove every dynamic call, platform behavior or possible interleaving.

Regression cases live in `tests/unit/test_witnessed_auto_controller.gd`, `test_day7_auto_reading.gd`, `test_quick_status_edge.gd`, `test_minesweeper_delivery_notice.gd` and the corresponding input suites. The standalone probes are `tests/manual/verify_startup_prompt.gd` and `tests/manual/contacts_touch_probe.gd`. Use the project test bootstrap for Contacts and the normal title bootstrap for startup.

## Source index

Each link identifies the primary system for a script. A linked owner may also serve other systems.

**Startup and title**
[StartupLoader](../../autoload/StartupLoader.gd), [ApplicationBootstrap](../../autoload/ApplicationBootstrap.gd), [StartupPrompt](../../scenes/startup/StartupPrompt.gd), [MenuScene](../../scripts/ui/MenuScene.gd), [TitleWelcome](../../scripts/ui/desktop/TitleWelcome.gd)

**Session routing and exit**
[SceneRouter](../../autoload/SceneRouter.gd), [SessionExitCoordinator](../../scripts/application/desktop/SessionExitCoordinator.gd), [MainGameScene](../../scripts/ui/MainGameScene.gd)

**Run progression and effects**
[GameState](../../autoload/GameState.gd), [EffectResolver](../../autoload/EffectResolver.gd), [RunLifecycle](../../scripts/domain/run/RunLifecycle.gd), [CausalDayAdvanceIdentityPort](../../scripts/application/run/CausalDayAdvanceIdentityPort.gd)

**Event and choice rules**
[SceneEventContract](../../scripts/domain/narrative/SceneEventContract.gd), [SceneEventCommandPort](../../scripts/application/narrative/SceneEventCommandPort.gd)

**Scene presentation and thought options**
[SceneHost](../../scripts/ui/SceneHost.gd), [SceneTransitionOverlay](../../scripts/ui/witnessed/SceneTransitionOverlay.gd)

**Story compilation and registration**
[DialogicEntryManifest](../../scripts/narrative/DialogicEntryManifest.gd), [DialogicTimelineCatalog](../../scripts/data/DialogicTimelineCatalog.gd), [ScenePassageCatalog](../../scripts/narrative/ScenePassageCatalog.gd), [NarrativeCaptionRegistry](../../scripts/narrative/NarrativeCaptionRegistry.gd), [StoryFile](../../scripts/data/StoryFile.gd)

**Dialogue playback**
[DialogicBridge](../../autoload/DialogicBridge.gd), [DialogicRuntimeAdapter](../../scripts/narrative/DialogicRuntimeAdapter.gd), [DialogicPreferenceAdapter](../../scripts/narrative/DialogicPreferenceAdapter.gd)

**Reading progress and History**
[SoloReadingSession](../../scripts/narrative/SoloReadingSession.gd), [SceneReadingHistory](../../scripts/narrative/SceneReadingHistory.gd), [NarrativeCaptionLedger](../../scripts/narrative/NarrativeCaptionLedger.gd), [ReadingTraversalOperation](../../scripts/narrative/ReadingTraversalOperation.gd), [FrozenRunContext](../../scripts/narrative/FrozenRunContext.gd), [FrozenPresentationContext](../../scripts/narrative/FrozenPresentationContext.gd)

**Caption display and self-talk**
[WitnessedCaptionLayer](../../scripts/ui/witnessed/WitnessedCaptionLayer.gd), [WitnessedSelfTalk](../../scripts/ui/witnessed/WitnessedSelfTalk.gd), [WitnessedCaptionTheme](../../scripts/ui/witnessed/WitnessedCaptionTheme.gd), [WitnessedSourceCanvas](../../scripts/ui/witnessed/WitnessedSourceCanvas.gd), [WitnessedRunPresentation](../../scripts/ui/witnessed/WitnessedRunPresentation.gd), [WitnessedPaletteRegistry](../../scripts/ui/witnessed/WitnessedPaletteRegistry.gd), [WitnessedHistory](../../scripts/ui/witnessed/WitnessedHistory.gd)

**Auto and Day 7 cards**
[UiTiming](../../scripts/ui/UiTiming.gd), [WitnessedAutoController](../../scripts/ui/witnessed/WitnessedAutoController.gd), [Day7PreludeSurface](../../scripts/ui/Day7PreludeSurface.gd)

**Skip and reading controls**
[SkipPolicy](../../scripts/narrative/SkipPolicy.gd), [WitnessedSkipController](../../scripts/ui/witnessed/WitnessedSkipController.gd), [WitnessedTransportButton](../../scripts/ui/witnessed/WitnessedTransportButton.gd), [WitnessedAcceptInput](../../scripts/ui/witnessed/WitnessedAcceptInput.gd), [WitnessedTransportRail](../../scripts/ui/witnessed/WitnessedTransportRail.gd), [WitnessedTransportRecovery](../../scripts/ui/witnessed/WitnessedTransportRecovery.gd)

**Accessibility and system speech**
[AccessibilityManager](../../autoload/AccessibilityManager.gd), [SystemTtsCoordinator](../../autoload/SystemTtsCoordinator.gd), [SystemTtsPort](../../scripts/accessibility/SystemTtsPort.gd), [SystemTtsDuckPort](../../scripts/audio/SystemTtsDuckPort.gd), [WitnessedSpeechStatus](../../scripts/ui/witnessed/WitnessedSpeechStatus.gd), [WitnessedAccessibleCaption](../../scripts/ui/witnessed/WitnessedAccessibleCaption.gd), [WitnessedAccessibleContinue](../../scripts/ui/witnessed/WitnessedAccessibleContinue.gd), [WitnessedAccessibleReviewCaption](../../scripts/ui/witnessed/WitnessedAccessibleReviewCaption.gd)

**Input, bindings and capture**
[InputManager](../../autoload/InputManager.gd), [ControlsActionRegistry](../../scripts/settings/ControlsActionRegistry.gd), [ControlsBindingRules](../../scripts/settings/ControlsBindingRules.gd), [ControlsCaptureSession](../../scripts/settings/ControlsCaptureSession.gd), [ControlsLegacyPresentation](../../scripts/settings/ControlsLegacyPresentation.gd), [SettingsControlsSheet](../../scripts/ui/SettingsControlsSheet.gd)

**Pause and resume**
[ApplicationLifecycleCoordinator](../../scripts/application/lifecycle/ApplicationLifecycleCoordinator.gd), [ProductionPauseController](../../scripts/application/lifecycle/ProductionPauseController.gd), [PauseSurface](../../scripts/ui/pause/PauseSurface.gd), [PauseTheme](../../scripts/ui/pause/PauseTheme.gd), [PauseActionButton](../../scripts/ui/pause/PauseActionButton.gd)

**Mutation gate and diagnostics**
[ApplicationMutationGate](../../scripts/application/transaction/ApplicationMutationGate.gd), [FatalDiagnosticProjector](../../scripts/application/transaction/FatalDiagnosticProjector.gd)

**Desktop application rules**
[DesktopAppRegistry](../../scripts/domain/desktop/DesktopAppRegistry.gd), [DesktopAppHostState](../../scripts/domain/desktop/DesktopAppHostState.gd), [DesktopRuntimeScripts](../../scripts/application/desktop/DesktopRuntimeScripts.gd)

**Desktop layout and navigation**
[ComputerDesktop](../../scripts/ui/ComputerDesktop.gd), [DesktopPanelSplit](../../scripts/ui/desktop/DesktopPanelSplit.gd), [DesktopTouchNavigation](../../scripts/ui/desktop/DesktopTouchNavigation.gd), [DesktopLauncherButton](../../scripts/ui/desktop/DesktopLauncherButton.gd), [DesktopHomeButton](../../scripts/ui/desktop/DesktopHomeButton.gd), [DesktopConfirmation](../../scripts/ui/desktop/DesktopConfirmation.gd), [AppWindowBase](../../scripts/ui/AppWindowBase.gd), [DesktopTheme](../../scripts/ui/desktop/DesktopTheme.gd)

**Local desktop clock**
[RoutineClock](../../scripts/ui/desktop/RoutineClock.gd)

**Contacts and invitations**
[ContactInvitationState](../../scripts/domain/contact/ContactInvitationState.gd), [ContactCommandPort](../../scripts/application/contact/ContactCommandPort.gd), [ContactsPresentationPort](../../scripts/application/contact/ContactsPresentationPort.gd), [SevenDayCalendar](../../scripts/domain/contact/SevenDayCalendar.gd)

**Contacts interface**
[ContactListApp](../../scripts/ui/ContactListApp.gd), [ContactsPanel](../../scripts/ui/contacts/ContactsPanel.gd), [ContactsRow](../../scripts/ui/contacts/ContactsRow.gd), [ContactsTheme](../../scripts/ui/contacts/ContactsTheme.gd)

**Board generation and verification**
[DeterministicRng32](../../scripts/domain/minesweeper/DeterministicRng32.gd), [MinesweeperBoardGenerator](../../scripts/domain/minesweeper/MinesweeperBoardGenerator.gd), [MinesweeperGeneratorKernel](../../scripts/domain/minesweeper/MinesweeperGeneratorKernel.gd), [MinesweeperNoGuessVerifier](../../scripts/domain/minesweeper/MinesweeperNoGuessVerifier.gd), [MinesweeperPreparationState](../../scripts/domain/minesweeper/MinesweeperPreparationState.gd), [MinesweeperBoardGenerationPort](../../scripts/application/minesweeper/MinesweeperBoardGenerationPort.gd), [MinesweeperBoardCatalog](../../scripts/domain/minesweeper/MinesweeperBoardCatalog.gd)

**Board moves and scoring**
[MinesweeperBoardReducer](../../scripts/domain/minesweeper/MinesweeperBoardReducer.gd), [MinesweeperBoardSchema](../../scripts/domain/minesweeper/MinesweeperBoardSchema.gd), [MinesweeperCapabilityRules](../../scripts/domain/minesweeper/MinesweeperCapabilityRules.gd), [BoardPerformance](../../scripts/domain/minesweeper/BoardPerformance.gd)

**Rounds, assignments and rewards**
[DesktopBoardState](../../scripts/domain/minesweeper/DesktopBoardState.gd), [DesktopConsequenceState](../../scripts/domain/desktop/DesktopConsequenceState.gd), [MinesweeperRoundCoordinator](../../scripts/application/minesweeper/MinesweeperRoundCoordinator.gd), [GameStateDesktopBoardPort](../../scripts/application/minesweeper/GameStateDesktopBoardPort.gd), [MinesweeperAssignmentsQuery](../../scripts/application/minesweeper/MinesweeperAssignmentsQuery.gd), [MinesweeperRegisterQuery](../../scripts/application/minesweeper/MinesweeperRegisterQuery.gd), [MinesweeperTaskData](../../scripts/resources/MinesweeperTaskData.gd)

**Challenge play and outcomes**
[DatingPhysicalOwner](../../scripts/application/run/DatingPhysicalOwner.gd), [DatingChallengeRules](../../scripts/application/run/DatingChallengeRules.gd), [DatingChallengeEnvelope](../../scripts/application/run/DatingChallengeEnvelope.gd), [DatingAttemptLedger](../../scripts/profile/DatingAttemptLedger.gd), [DatingPresentationPort](../../scripts/application/run/DatingPresentationPort.gd), [SceneChallengePanel](../../scripts/ui/SceneChallengePanel.gd)

**Board interface and preferences**
[MinesweeperApp](../../scripts/ui/MinesweeperApp.gd), [MinesweeperPanelPort](../../scripts/application/minesweeper/MinesweeperPanelPort.gd), [MinesweeperPresentationPort](../../scripts/application/minesweeper/MinesweeperPresentationPort.gd), [MinesweeperBoardPresentationQuery](../../scripts/application/minesweeper/MinesweeperBoardPresentationQuery.gd), [MinesweeperActionButton](../../scripts/ui/minesweeper/MinesweeperActionButton.gd), [MinesweeperCell](../../scripts/ui/minesweeper/MinesweeperCell.gd), [MinesweeperChromeCopy](../../scripts/ui/minesweeper/MinesweeperChromeCopy.gd), [MinesweeperDock](../../scripts/ui/minesweeper/MinesweeperDock.gd), [MinesweeperGrid](../../scripts/ui/minesweeper/MinesweeperGrid.gd), [MinesweeperInformationSheet](../../scripts/ui/minesweeper/MinesweeperInformationSheet.gd), [MinesweeperPaletteRegistry](../../scripts/ui/minesweeper/MinesweeperPaletteRegistry.gd), [MinesweeperPanel](../../scripts/ui/minesweeper/MinesweeperPanel.gd), [MinesweeperRegister](../../scripts/ui/minesweeper/MinesweeperRegister.gd), [MinesweeperScrollRail](../../scripts/ui/minesweeper/MinesweeperScrollRail.gd), [MinesweeperSheetRow](../../scripts/ui/minesweeper/MinesweeperSheetRow.gd), [MinesweeperTheme](../../scripts/ui/minesweeper/MinesweeperTheme.gd), [MinesweeperWorksheet](../../scripts/ui/minesweeper/MinesweeperWorksheet.gd), [MinesweeperWorksheetLayout](../../scripts/ui/minesweeper/MinesweeperWorksheetLayout.gd)

**Shop and purchase rules**
[SceneShopPurchaseRules](../../scripts/domain/shop/SceneShopPurchaseRules.gd), [RunNotePurchaseRules](../../scripts/domain/shop/RunNotePurchaseRules.gd), [MinesweeperShopRegistry](../../scripts/domain/shop/MinesweeperShopRegistry.gd), [ShopPresentationPort](../../scripts/application/shop/ShopPresentationPort.gd), [ShopItemData](../../scripts/resources/ShopItemData.gd)

**Shop interface**
[ShopApp](../../scripts/ui/ShopApp.gd), [ShopItemBox](../../scripts/ui/ShopItemBox.gd), [ShopCatalogProjection](../../scripts/ui/shop/ShopCatalogProjection.gd), [ShopCopy](../../scripts/ui/shop/ShopCopy.gd), [ShopItemArt](../../scripts/ui/shop/ShopItemArt.gd), [ShopTheme](../../scripts/ui/shop/ShopTheme.gd), [SupportzConfirmation](../../scripts/ui/shop/SupportzConfirmation.gd)

**Gallery, replay and library**
[GalleryReplayOwner](../../scripts/application/ending/GalleryReplayOwner.gd), [GalleryScene](../../scripts/ui/GalleryScene.gd), [DialogueLibraryCatalogue](../../scripts/narrative/DialogueLibraryCatalogue.gd), [PresentationSignature](../../scripts/domain/narrative/PresentationSignature.gd), [ArtworkGallery](../../scripts/ui/gallery/ArtworkGallery.gd), [DialogueLibrary](../../scripts/ui/gallery/DialogueLibrary.gd), [GalleryCanvas](../../scripts/ui/gallery/GalleryCanvas.gd), [GalleryRecordButton](../../scripts/ui/gallery/GalleryRecordButton.gd), [GalleryRecordCatalog](../../scripts/ui/gallery/GalleryRecordCatalog.gd), [GalleryRecordIndex](../../scripts/ui/gallery/GalleryRecordIndex.gd), [GalleryRecordPaper](../../scripts/ui/gallery/GalleryRecordPaper.gd), [GalleryReplayButton](../../scripts/ui/gallery/GalleryReplayButton.gd), [GalleryTheme](../../scripts/ui/gallery/GalleryTheme.gd), [GalleryVersionRegister](../../scripts/ui/gallery/GalleryVersionRegister.gd)

**Profile, discoveries and witnesses**
[ProfileManager](../../autoload/ProfileManager.gd), [ProfileSchema](../../scripts/profile/ProfileSchema.gd), [ProfileFile](../../scripts/profile/ProfileFile.gd), [CaptionWitnessLedger](../../scripts/profile/CaptionWitnessLedger.gd), [ObserverEvidence](../../scripts/profile/ObserverEvidence.gd)

**Save slots and checkpoints**
[SaveManager](../../autoload/SaveManager.gd), [SaveDocumentSchema](../../scripts/infrastructure/save/SaveDocumentSchema.gd), [CheckpointJournal](../../scripts/infrastructure/save/CheckpointJournal.gd), [SaveManagerCheckpointPort](../../scripts/application/run/SaveManagerCheckpointPort.gd), [SaveManagerNarrativeCheckpointPort](../../scripts/application/narrative/SaveManagerNarrativeCheckpointPort.gd), [RunSnapshotSchema](../../scripts/domain/run/RunSnapshotSchema.gd)

**Load, recovery and rollback**
[AudioRestoreParticipant](../../scripts/application/restore/AudioRestoreParticipant.gd), [DesktopBoardRestoreParticipant](../../scripts/application/restore/DesktopBoardRestoreParticipant.gd), [DesktopConsequenceRestoreParticipant](../../scripts/application/restore/DesktopConsequenceRestoreParticipant.gd), [LocalizationRestoreParticipant](../../scripts/application/restore/LocalizationRestoreParticipant.gd), [NarrativeRestoreParticipant](../../scripts/application/restore/NarrativeRestoreParticipant.gd), [ProfileRestoreParticipant](../../scripts/application/restore/ProfileRestoreParticipant.gd), [RestoreParticipantScripts](../../scripts/application/restore/RestoreParticipantScripts.gd), [RouteRestoreParticipant](../../scripts/application/restore/RouteRestoreParticipant.gd), [RunRestoreParticipant](../../scripts/application/restore/RunRestoreParticipant.gd)

**Backup and quick actions**
[BackupPresentationPort](../../scripts/application/backup/BackupPresentationPort.gd), [PauseBackupPresentationPort](../../scripts/application/lifecycle/PauseBackupPresentationPort.gd), [BackupApp](../../scripts/ui/BackupApp.gd), [DesktopQuickCommands](../../scripts/ui/desktop/DesktopQuickCommands.gd), [PauseQuickCommands](../../scripts/ui/pause/PauseQuickCommands.gd), [QuickStatusEdge](../../scripts/ui/desktop/QuickStatusEdge.gd), [BackupDrawer](../../scripts/ui/backup/BackupDrawer.gd), [BackupKey](../../scripts/ui/backup/BackupKey.gd), [BackupTheme](../../scripts/ui/backup/BackupTheme.gd)

**Installation and identity allocation**
[DesktopIdentity](../../scripts/domain/desktop/DesktopIdentity.gd), [DesktopIdentityNonceIssuer](../../scripts/application/desktop/DesktopIdentityNonceIssuer.gd), [DesktopIssuerRootStore](../../scripts/infrastructure/identity/DesktopIssuerRootStore.gd), [CryptoDesktopNamespaceSource](../../scripts/infrastructure/identity/CryptoDesktopNamespaceSource.gd)

**Continuation and publication**
[DesktopContinuationOperationJournal](../../scripts/infrastructure/save/DesktopContinuationOperationJournal.gd), [DesktopPublicationLedger](../../scripts/infrastructure/save/DesktopPublicationLedger.gd)

**Filesystem and replacement**
[FileOps](../../scripts/infrastructure/storage/FileOps.gd), [JsonFileStorage](../../scripts/infrastructure/storage/JsonFileStorage.gd), [StorageAdapter](../../scripts/infrastructure/storage/StorageAdapter.gd)

**Serialization and validation**
[StrictJson](../../scripts/validation/StrictJson.gd), [CanonicalJsonWriter](../../scripts/validation/CanonicalJsonWriter.gd), [JsonSchemaValidator](../../scripts/validation/JsonSchemaValidator.gd), [ReadOnlyData](../../scripts/domain/ReadOnlyData.gd)

**Settings and reset**
[SettingsOutputTransactions](../../scripts/settings/SettingsOutputTransactions.gd), [SettingsPreferenceRegistry](../../scripts/settings/SettingsPreferenceRegistry.gd), [SettingsPaletteRegistry](../../scripts/settings/SettingsPaletteRegistry.gd), [SettingsContent](../../scripts/ui/SettingsContent.gd), [SettingsPanelController](../../scripts/ui/SettingsPanelController.gd), [SettingsResetConfirmation](../../scripts/ui/SettingsResetConfirmation.gd), [SettingsTheme](../../scripts/ui/SettingsTheme.gd), [SettingsApp](../../scripts/ui/SettingsApp.gd), [Setting](../../scripts/ui/Setting.gd)

**Localization and typography**
[LocalizationManager](../../autoload/LocalizationManager.gd), [LocalizationCatalog](../../scripts/localization/LocalizationCatalog.gd), [StoryLocalization](../../scripts/localization/StoryLocalization.gd), [LocalizationSchema](../../scripts/localization/LocalizationSchema.gd), [LocalizedBinding](../../scripts/ui/LocalizedBinding.gd), [LocalePresentationRoot](../../scripts/ui/LocalePresentationRoot.gd), [UiTypography](../../scripts/ui/UiTypography.gd)

**Art, palette and transitions**
[ArtManifest](../../scripts/data/ArtManifest.gd), [SceneArtView](../../scripts/ui/art/SceneArtView.gd), [WitnessedArtLayer](../../scripts/ui/witnessed/WitnessedArtLayer.gd), [WeekTint](../../scripts/ui/theme/WeekTint.gd)

**Audio playback**
[AudioManager](../../autoload/AudioManager.gd), [AudioManifest](../../scripts/data/AudioManifest.gd), [AudioPlaybackPort](../../scripts/audio/AudioPlaybackPort.gd)

**Window mode and display**
[WindowModeManager](../../autoload/WindowModeManager.gd), [WindowModePort](../../scripts/display/WindowModePort.gd)

**Data catalogues**
[DataCatalog](../../scripts/data/DataCatalog.gd), [PackedCatalog](../../scripts/data/PackedCatalog.gd)

**Performance observation**
[SceneValidationTiming](../../scripts/narrative/SceneValidationTiming.gd)

**Retained assignment and earlier rules**
[PairDeckDraw](../../scripts/domain/relationship/PairDeckDraw.gd), [NewRunMaterials](../../scripts/infrastructure/save/NewRunMaterials.gd), [ScheduleActionRegistry](../../scripts/domain/schedule/ScheduleActionRegistry.gd), [DatingEndingRules](../../scripts/domain/ending/DatingEndingRules.gd), [MinesweeperRoundContract](../../scripts/domain/minesweeper/MinesweeperRoundContract.gd)
