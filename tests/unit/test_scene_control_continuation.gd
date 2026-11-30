extends "res://addons/gut/test.gd"
## Detached reading plans only: no native execution, Profile effects, or disk proof.
## Run in a dedicated process because fixture registration is immutable.
const FIXTURE := preload("res://tests/support/SceneDayReadingFixture.gd")
const PLAYABLE := preload("res://tests/support/ScenePlayableFixture.gd")
const OP := preload("res://scripts/narrative/ReadingTraversalOperation.gd")

func before_all() -> void:
	var registration := PLAYABLE.new()
	var configured: Dictionary = registration._install_registration()
	assert_true(configured.ok, str(configured))

func _at_playable() -> RefCounted:
	var created: Dictionary = FIXTURE.create_session()
	assert_true(created.ok, str(created))
	if not created.ok: return null
	var session: RefCounted = created.value
	var entered: Dictionary = FIXTURE.enter(session, FIXTURE.B, "control:1")
	assert_true(entered.ok, str(entered))
	if not entered.ok: return null
	var incoming: Dictionary = session.prepare_scene_next(FIXTURE.frontier(session),
		func(_beat: Dictionary) -> bool: return false)
	assert_true(incoming.ok, str(incoming))
	if not incoming.ok: return null
	var held: Dictionary = OP.project_view(incoming.value, "destination")
	assert_true(held.ok, str(held))
	if not held.ok: return null
	var restored: Dictionary = session.restore(held.value, FIXTURE.B)
	assert_true(restored.ok, str(restored))
	return session if restored.ok else null

func test_continuation_plans_one_visible_caption_without_mutating_held_custody() -> void:
	var session := _at_playable()
	if session == null: return
	var before: Dictionary = session.capture({})
	assert_true(before.ok, str(before))
	var planned: Dictionary = session.scene_control_continuation_view()
	assert_true(planned.ok, str(planned))
	if not planned.ok: return
	var plan: Dictionary = planned.value
	assert_eq(plan.schema_version, 3)
	assert_eq(plan.source_reading.boundary, "control")
	assert_eq(plan.path.size(), 1)
	assert_eq(plan.traversed_captions, [], "B second must be shown, never silently traversed.")
	assert_eq(plan.destination.kind, "line")
	assert_eq(plan.destination.caption.beat.line_id, "line.scene.test.b.two")
	assert_eq(session.capture({}), before, "Planning cannot release control or publish into the live ledger.")
	var projected: Dictionary = OP.project_view(plan, "destination")
	assert_true(projected.ok, str(projected))
	if not projected.ok: return
	assert_eq(projected.value.ledger.captions.size(), 1)
	assert_eq(session.capture({}), before, "Projection grants no commit or native installation authority.")

func test_continuation_records_the_authored_thought_on_the_same_reading_step() -> void:
	var session := _at_playable()
	if session == null: return
	var target: int = session.scene_index + 1
	var nodes: Array = session._scene_programmes[FIXTURE.B].nodes.duplicate(true)
	nodes[target]["self_talk"] = {"line_id": "line.scene.test.b.thought"}
	session._scene_programmes[FIXTURE.B] = session._scene_programmes[FIXTURE.B].merged({"nodes": nodes}, true)
	var planned: Dictionary = session.scene_control_continuation_view()
	assert_true(planned.ok, str(planned))
	if not planned.ok: return
	assert_eq(planned.value.paired_lines, {nodes[target].line_id: "line.scene.test.b.thought"})
	var projected := OP.project_view(planned.value, "destination")
	assert_true(projected.ok, str(projected))
	if not projected.ok: return
	assert_eq(projected.value.frontier.line_id, nodes[target].line_id)
	assert_eq(projected.value.player_progress.history_sections.back().last_line_id, "line.scene.test.b.thought")
	assert_true(OP.validated_scene_opposite_view(projected.value, FIXTURE.B, nodes).ok)

func test_retained_live_state_binds_history_cursor_progress_and_operation() -> void:
	var session := _at_playable()
	if session == null: return
	var reading: Dictionary = session.capture({}).value
	var retained: Dictionary = session._retain_scene_live(reading)
	assert_true(retained.ok)
	if not retained.ok: return
	assert_true(session._matches_scene_live(retained.value))
	assert_eq(retained.reading, reading)
	assert_true(retained.reading.player_progress.is_read_only())
	assert_true(retained.reading.ledger.captions.is_read_only())
	assert_true(reading.frontier.is_read_only())
	assert_true(session.ledger._sequence.is_read_only())
	var changed := reading.duplicate(true)
	changed.ledger.captions[0].publication_id = "changed"
	assert_false(session._retain_scene_live(changed).ok)
	session.scene_index += 1
	assert_false(session._matches_scene_live(retained.value))
	session.scene_index -= 1
	var progress: Dictionary = session.player_progress
	session.player_progress = progress.merged({"story_day": progress.story_day + 1}, true)
	assert_false(session._matches_scene_live(retained.value))
	session.player_progress = progress
	var operation: Dictionary = session.next_operation
	session.next_operation = {"changed": true}
	assert_false(session._matches_scene_live(retained.value))
	session.next_operation = operation
	assert_true(session._matches_scene_live(retained.value))

func test_live_transition_fork_matches_cold_restore_and_preserves_source() -> void:
	var source := _at_playable()
	if source == null: return
	var before: Dictionary = source.capture({})
	var planned: Dictionary = source.scene_control_continuation_view()
	assert_true(planned.ok, str(planned))
	if not planned.ok: return
	var forked: Dictionary = source._fork_scene_transition(planned.value)
	assert_true(forked.ok, str(forked))
	if not forked.ok: return
	var live: RefCounted = forked.value.candidate
	var reading: Dictionary = forked.value.reading
	var cold: RefCounted = FIXTURE.SESSION.new()
	assert_true(cold.configure_scene().ok)
	assert_true(cold.restore(reading, FIXTURE.B).ok)
	assert_eq(live.capture(reading.frontier), cold.capture(reading.frontier))
	assert_eq(live.capture(reading.frontier).value, reading)
	assert_eq(live._progress_publication, 2)
	assert_same(live.player_progress, reading.player_progress)
	assert_true(reading.is_read_only())
	assert_eq(live.ledger.snapshot().captions.size(), 1)
	assert_eq(live.ledger.snapshot().captions.back(), planned.value.destination.caption)
	assert_true(live.next_operation.is_empty())
	assert_eq(source.capture({}), before)
	assert_eq(live.prepare_scene_next(reading.frontier, func(_beat: Dictionary) -> bool: return false),
		cold.prepare_scene_next(reading.frontier, func(_beat: Dictionary) -> bool: return false))
	assert_eq(source.capture({}), before)

func test_live_entry_fork_admission_keeps_source_progress_and_history_detached() -> void:
	var source := _at_playable()
	if source == null: return
	var before: Dictionary = source.capture({})
	var fork: RefCounted = source._fork_scene_live()
	assert_eq(fork.capture({}), before)
	assert_same(fork.player_progress, source.player_progress)
	assert_same(fork._scene_programmes, source._scene_programmes)
	assert_true(fork.player_progress.is_read_only())
	assert_false(is_same(fork.ledger, source.ledger))
	fork.mark_next_caption_as_checkpoint()
	var entered: Dictionary = FIXTURE.enter(fork, FIXTURE.A, "fork:next-entry")
	assert_true(entered.ok, str(entered))
	if not entered.ok: return
	var captured: Dictionary = fork.capture(FIXTURE.frontier(fork))
	assert_true(captured.ok, str(captured))
	assert_eq(fork.latest_entry, FIXTURE.A)
	assert_true(fork._scene_programmes.has(FIXTURE.A))
	assert_false(source._scene_programmes.has(FIXTURE.A))
	assert_eq(fork.scene_occurrence, "fork:next-entry")
	assert_false(is_same(fork.player_progress, source.player_progress))
	assert_eq(captured.value.player_progress.recovery_anchor.entry_id, FIXTURE.A)
	assert_eq(captured.value.ledger.captions.size(), 1)
	assert_eq(source.capture({}), before)
	assert_eq(source.latest_entry, FIXTURE.B)

func test_ordinary_next_cannot_release_control_and_continuation_refuses_caption_source() -> void:
	var session := _at_playable()
	if session == null: return
	var before: Dictionary = session.capture({})
	assert_false(session.prepare_scene_next({}, func(_beat: Dictionary) -> bool: return false).ok)
	assert_eq(session.capture({}), before)
	var planned: Dictionary = session.scene_control_continuation_view()
	assert_true(planned.ok, str(planned))
	if not planned.ok: return
	var projected: Dictionary = OP.project_view(planned.value, "destination")
	assert_true(projected.ok, str(projected))
	if not projected.ok: return
	var restored: Dictionary = session.restore(projected.value, FIXTURE.B)
	assert_true(restored.ok, str(restored))
	if not restored.ok: return
	var caption_before: Dictionary = session.capture(FIXTURE.frontier(session))
	assert_false(session.scene_control_continuation_view().ok, "A caption must use ordinary caption admission.")
	assert_eq(session.capture(FIXTURE.frontier(session)), caption_before)

func test_continuation_cannot_skip_second_caption_to_end_control() -> void:
	var session := _at_playable()
	if session == null: return
	var planned: Dictionary = session.scene_control_continuation_view()
	assert_true(planned.ok, str(planned))
	if not planned.ok: return
	var forged: Dictionary = planned.value.duplicate(true)
	var nodes: Array = session._scene_programmes[FIXTURE.B].nodes
	var second: int = forged.destination.program_index
	var end: int = nodes[second].next
	assert_eq(nodes[end].kind, "control")
	forged.path.append({"from": second, "to": end})
	forged.traversed_captions = [forged.destination.caption.duplicate(true)]
	forged.destination = {"kind": "control", "program_index": end, "caption": null}
	assert_false(OP.validate_scene_path(forged, nodes).ok,
		"Even an internally consistent suffix cannot turn continuation into silent Next.")
	assert_eq(session.boundary, "control")

func test_continuation_refuses_end_control_without_following_caption() -> void:
	var session := _at_playable()
	if session == null: return
	var planned: Dictionary = session.scene_control_continuation_view()
	assert_true(planned.ok, str(planned))
	if not planned.ok: return
	var caption: Dictionary = OP.project_view(planned.value, "destination")
	assert_true(caption.ok, str(caption))
	if not caption.ok: return
	assert_true(session.restore(caption.value, FIXTURE.B).ok)
	var to_end: Dictionary = session.prepare_scene_next(FIXTURE.frontier(session),
		func(_beat: Dictionary) -> bool: return false)
	assert_true(to_end.ok, str(to_end))
	if not to_end.ok: return
	var end: Dictionary = OP.project_view(to_end.value, "destination")
	assert_true(end.ok, str(end))
	if not end.ok: return
	assert_true(session.restore(end.value, FIXTURE.B).ok)
	var before: Dictionary = session.capture({})
	assert_false(session.scene_control_continuation_view().ok,
		"End belongs to its registered marker owner, never generic continuation.")
	assert_eq(session.capture({}), before)
