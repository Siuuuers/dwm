# Current Scene state — 25 October 2026

## Approved result

Load restores the exact full caption, current board, selected choices, Challenge
outcomes and gameplay values. It does not replay prior gameplay actions.
Load accepts the current save document and Run snapshot formats. Slot inspection
shows incompatible formats as unavailable and leaves the stored bytes intact.

If a shipped story registration removes the saved caption, Load resumes at the
newest surviving checkpoint in the slot's retained reading history. If none
survives, Load resumes at the first caption of the saved day’s opening entry.
The story export records that entry from the authored start or the transition
into the day. Moving the reading position keeps
the slot's gameplay, board, purchases, and claimed rewards.

Start makes a Challenge available. Finish resolves never-started, unfinished,
won, lost or perfect and enters the corresponding registered dialogue. The
internal `won` value is the player's solved result. Perfect takes precedence
where registered. Keep the exact active board and required reward/counter state.

All selected choices remain in the Run. Current entry and stable caption locate
progress after branches converge. Resolve a branch only when all its inputs are
known; do not precompute a future Challenge result. Existing choices/outcomes
and the installed reading catalogue own current-day History.

## Reproducible gameplay

A manual slot shows the day and save time. Loading it restores the Run as it
stood at Save, including its balance and purchases. Global Profile discoveries
continue across Loads. Readers can retain the read-only dictionary returned by
`get_profile_snapshot()` across later Profile changes. Callers that edit a full
Profile before committing request a writable `make_profile_draft()`.

Given the same starting Run, Profile, identity issuer state, authored content,
seeded board streams and ordered gameplay commands, the player should reach the
same caption, choices, board, inventory and rewards. For example, flagging a
cell and then revealing a mine on the same board must select the same flagged
cell, explosion and payout. Compare accepted gameplay commands after the input
handler distinguishes taps, holds and drags. On the board, the hold threshold
is 500 milliseconds from the observed press, including when release arrives
before the next rendered frame. The slot clock records when the
player saved and can differ between otherwise identical playthroughs.

## Single current-state owner

The Scene section contains registration identity, current occurrence, current
entry, notification, current Challenge descriptor and an optional Contacts
return frame. Board and attempt data remain with their existing physical owners.
Choices and outcomes remain in gameplay. Do not duplicate them in Scene.

The current Challenge descriptor contains its registered Challenge ID and stable
playable identity. Derive the physical command from these current facts. Do not
construct historical receipts to satisfy old validators.

Contacts keeps its behavior, message data, invitation rules and UI. The owner
explicitly approved adapting only its shared Scene return bookkeeping. Store one
parent frame, with its registered return target. Nested Contacts remain refused.
Retain the closed board through Contacts as before.

## Save transaction

For choices, recalls, Contacts and Challenge Finish, prepare the destination and
consequences before the durable Run write. Save them together. Adopt the native
destination only after success. A failed write leaves the source and an exact
live retry candidate. A changed choice cannot silently commit the older choice.
After a successful write, fresh Load restores the destination directly.

The current Run file omits command receipts and applied transaction-ID arrays.
Live retries and rollback retain transient operation state. Load starts a fresh
live retry session. Safe writes and exact selected-file revision checks remain.

Physical Profile writes and Run writes are separate operations. Preserve active
attempt references and Load branch allocation so a selected earlier board is
not replaced by newer Profile progress. Validate current physical facts, not
all historical closures. Global reading and Gallery records never rewind.
Normal Quit, including closing the window, writes pending reading discoveries
to the global Profile. Each save slot keeps its existing checkpoint.

## Ordinary passage completion

The owner approved converting the existing umbrella block in Day7, entry
`ending.alone.normal`, into ordinary Scene playback. Preserve its 22 captions and
line IDs exactly. Passive Start precedes `.001`; Finish follows `.022`.
`passage.umbrella` identifies this complete block. Finish unlocks Gallery and
returns to title. This bounded conversion does not author the planned second
ending or change other route rules.

Completed lifecycle plus the registered final caption defines completion. No
separate ending plan, retained source checkpoint or ending selector is needed.
Scene owns caption playback, Pause and Load through the final line. The
profile-first Finish write supports retry. Gallery replays the unlocked passage
without changing the completed Run.

## Qualification

PR #97 contains the coordinated candidate. Cloud native generation must produce
registration and API inventories before final acceptance. Import, unit,
integration, rendered fresh-process Load and exported-startup checks must pass.
A smaller file or less historical validation does not establish a speedup.
No local Godot test qualifies this change.

## Compact local History — 5 November 2026

Local History stores at most three blocks: current checkpoint and the previous
two. Each record contains `checkpoint_id` (the stable first line ID of the
selected checkpoint path) and `last_line_id`. The display follows the authored
programme between those endpoints, including ordinary passage transitions and
paired thoughts. Mid-block Next reconstructs that selected prefix; it does not
unlock its skipped text in the global Library. Branch decisions start a new
block, so another branch is never inferred from catalogue order.

Scene playback retains one current caption publication and its occurrence frame.
Publication numbering continues across discarded captions. Capture, live forks,
and current-state comparisons therefore do not grow with reading length.
Historical display cannot capture or restore playback state, publish captions,
or write Profile discoveries. Old development saves with line-list History
records are incompatible; no migration is provided.

Global Library discoveries remain Profile-owned and survive loading an older
Run save. Only explicit Library/profile reset clears them.
