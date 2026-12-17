# Desktop day planner

Retired on 22 November 2026. The seven-day story advances through authored scene entries. The Computer offers five apps. Earlier planner code and its tests are available at commit `2c3b208`.

The planner controller let players fill daily action slots and confirm warnings. Its downstream guard and publication ledger checked planner commits. The catalog projection exposed actions as UI resources. The retirement removes those paths, their dedicated checks, the unused calendar icon, and planner-specific translations. The unused GameState scheduling commands, warning queries and publication signals were removed with their contract tests. The historical schedule gate no longer runs as a New Game check.

Saved state still carries information shared by Contacts, hospital and dating recovery, and rollback. The empty schedule view retains its persisted shape. Five unused day-resolution getters were removed; the stored receipts and schedule remain available through the existing serializer. Older evidence records remain tied to the revision that produced them.

The separate `SceneDayProgression` prototype mapped a synthetic seven-day document and `day.complete` events to a next-day or ending descriptor. Its only caller was its fixture suite. New Game uses the registered first target, and the game follows authored `scene.transition` markers through the final passage. The prototype contributed no saved fields.

The retained hospital-state and desktop-continuation fixtures live under `tests/support/retained/`, which the game export excludes. Tests still use them to construct hospital resolution receipts, remapped boards and day identities for the real owners. Current selected Load restores the saved Scene branch, board and reading position directly.

The Scene launcher once used separate registry methods to omit the day planner. Both desktop modes now list the same five workspaces through `get_ids()` and look them up with `get_record()`. The removed aliases stored no state.

The retired Hospital planner sorted committed date slots, recorded missed dates and constructed Sylvia’s schedule witness. Authored Scene transitions replaced that schedule flow. Contacts still validates stored schedule and condition witnesses and consumes their care follow-ups. The care and invitation-closure suites share a fixture for the historical schedule receipt.

The old schedule calculated penalties and emitted Hospital or fainting signals from its day-end and immediate-faint commands. Only test fixtures still called those writers. Current Scene passage and day transitions use their authored destinations. Restoring a retained Hospital resolution still reads its saved condition, recovery, and route values.

The former planner used a catalog of 20 actions. The Windows player excludes the frozen v1 catalog and `ScheduleActionRegistry`. The source files remain available for historical validation, tests and evidence generation. The player also excludes `ScheduleStateSchema`. The dating ledger and physical owner use `CanonicalJsonWriter` directly. The former wrapper and `PresentationCompletionProvenance` now live under `tests/support/retained/` for archived hash checks and the Hospital presentation fixture.
