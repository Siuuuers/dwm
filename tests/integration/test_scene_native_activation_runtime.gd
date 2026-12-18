extends "res://tests/integration/dialogic_runtime_fixture.gd"
## Actual installed native restoration, with detached TEST scene admission.
## Proves saved caption installation, not Save9 persistence or issuer admission.
const ADAPTER := preload("res://scripts/narrative/DialogicRuntimeAdapter.gd")
const BASE := preload("res://tests/support/SceneDayReadingFixture.gd")
const GATE := preload("res://scripts/application/transaction/ApplicationMutationGate.gd")
const STYLE := "res://dialogic/styles/witnessed_caption_style.tres"

class NativeBridge extends "res://autoload/DialogicBridge.gd":
	var localization: Node
	var history_projections := 0
	var checkpoint_captures := 0
	var marker_checks := 0
	func capture_scene_pending_marker(include_control: bool = true) -> Dictionary:
		marker_checks += 1
		return super.capture_scene_pending_marker(include_control)
	func capture_reading_checkpoint(complete_reveal: bool = false) -> Dictionary:
		checkpoint_captures += 1
		return super.capture_reading_checkpoint(complete_reveal)
	func _scene_day_history(frontier: Dictionary) -> Dictionary:
		history_projections += 1
		return super._scene_day_history(frontier)
	func _current_locale() -> String:
		return localization.get_locale()

class CountingAdapter extends ADAPTER:
	var line_reads := 0
	func _current_skip_text(allow_paused: bool = false) -> DialogicTextEvent:
		line_reads += 1
		return super._current_skip_text(allow_paused)
	var publication_checks := 0
	func _current_caption_is_published() -> bool:
		publication_checks += 1
		return super._current_caption_is_published()
	var projections := 0
	func project_scene_control_frontier(session: RefCounted, include_identity: bool = true) -> Dictionary:
		projections += 1
		return super.project_scene_control_frontier(session, include_identity)

class CountingSession extends "res://scripts/narrative/SoloReadingSession.gd":
	var captures := 0
	func _capture_scene(frontier: Dictionary, operation: Variant = null) -> Dictionary:
		captures += 1
		return super._capture_scene(frontier, operation)

class CountingLedger extends "res://scripts/narrative/NarrativeCaptionLedger.gd":
	var snapshots := 0
	func snapshot() -> Dictionary:
		snapshots += 1
		return super.snapshot()

class ContinuationProbe extends RefCounted:
	var calls := 0
	func context() -> Dictionary: return {"ok": false}
	func continue_optional_scene_challenge() -> Dictionary:
		calls += 1
		return {"ok": false, "code": &"TEST.unexpected_continuation"}

var _results: Array[Dictionary] = []
var _bridge: Node

func before_all() -> void:
	assert_true(BASE.configure().ok)

func before_each() -> void:
	_results.clear()
	_profile_before = get_node("/root/ProfileManager").get_profile_snapshot()
	_mount_dialogic_runtime()
	var layout: Node = _runtime.Styles.load_style(STYLE, _viewport)
	assert_not_null(layout)
	if not layout.is_node_ready(): await layout.ready
	_adapter = CountingAdapter.new()
	assert_true(_adapter.bind_runtime(_runtime).ok)
	_adapter.caption_publication_recorded.connect(func(result: Dictionary) -> void: _results.append(result.duplicate(true)))

	_bridge = NativeBridge.new()
	# The detached Bridge uses the actual locale owner without startup wiring.
	_bridge.localization = get_node("/root/LocalizationManager")
	autofree(_bridge)
	_bridge._runtime_adapter = _adapter

func test_real_native_restores_saved_second_caption_without_executing_end_or_republishing() -> void:
	var created: Dictionary = BASE.create_session()
	assert_true(created.ok)
	var session: RefCounted = created.value
	assert_true(BASE.enter(session, BASE.B, "TEST.native.restore").ok)
	var advanced: Dictionary = BASE.advance_detached(session)
	assert_true(advanced.ok)
	var saved: Dictionary = BASE.checkpoint(session)
	assert_true(saved.ok)
	assert_eq(saved.value.reading_session.frontier.line_id, "line.scene.test.b.two")
	var ledger: Dictionary = session.ledger.snapshot().duplicate(true)
	var confirmations: Array[String] = []
	var markers: Array = []
	_bridge.scene_activation_confirmed.connect(func(id: String) -> void: confirmations.append(id))
	_adapter.runtime_signal_event.connect(func(value: Variant) -> void: markers.append(value))
	assert_true(_bridge.stage_scene_reading_restore(saved.value, "restore.native").ok)
	assert_false(_adapter.has_active_playback(), "silent staging starts no native timeline")
	assert_true(_bridge.begin_scene_activation("restore.native").ok)
	for frame: int in 30:
		if not confirmations.is_empty(): break
		await get_tree().process_frame
	assert_eq(confirmations, ["restore.native"])
	assert_true(_bridge.validate_scene_activation("restore.native").ok)
	assert_eq(_adapter.current_line_id(), "line.scene.test.b.two")
	var restored: RefCounted = _bridge._reading_session
	var original_text: String = _adapter._caption_event.text
	_adapter._caption_event.text = original_text + "!"
	assert_eq(_adapter.reconcile_scene_publication(restored).code, &"scene_source_boundary_invalid")
	assert_eq(_adapter._scene_source_boundary(restored).code, &"scene_source_boundary_invalid")
	_adapter._caption_event.text = original_text
	assert_true(_adapter._scene_source_boundary(restored).ok)
	_bridge.marker_checks = 0
	_bridge.can_next_current_line()
	assert_eq(_bridge.marker_checks, 1, "Next still verifies the native end marker")
	assert_eq(_adapter.capture_reading_frontier().value, saved.value.reading_session.frontier)
	assert_eq(_bridge._reading_session.ledger.snapshot(), ledger)
	var boundary: Dictionary = _bridge.capture_scene_event_boundary()
	assert_true(boundary.ok)
	if boundary.ok:
		assert_eq(boundary.value.anchor.session_id, "TEST.native.restore")
		assert_ne(boundary.value.anchor.session_id, saved.value.reading_session.ledger.session_token)
		assert_true(_bridge.validate_scene_event_anchor(boundary.value.anchor, saved.value).ok)
		var forged: Dictionary = boundary.value.anchor.duplicate(true)
		forged.session_id = saved.value.reading_session.ledger.session_token
		assert_false(_bridge.validate_scene_event_anchor(forged, saved.value).ok)
	assert_false(_results.is_empty(), "native text_started was actually observed")
	for result: Dictionary in _results:
		assert_true(result.ok)
		assert_true(result.get("value", {}).get("duplicate", false), "restore reuses only the committed publication")
	assert_eq(markers, [], "future end marker cannot execute while restoring source caption")
	assert_true(_bridge.begin_scene_activation("restore.native").ok)
	assert_eq(confirmations.size(), 1)

func test_real_native_restores_control_as_held_predecessor_and_consumes_source_once() -> void:
	var created: Dictionary = BASE.create_session()
	assert_true(created.ok)
	var session: RefCounted = created.value
	assert_true(BASE.enter(session, BASE.B, "TEST.native.control").ok)
	assert_true(BASE.advance_detached(session).ok)
	var caption: Dictionary = BASE.checkpoint(session)
	assert_true(caption.ok)
	assert_true(BASE.advance_detached(session).ok)
	var control: Dictionary = session.capture({})
	assert_true(control.ok)
	assert_eq(control.value.boundary, "control")
	var checkpoint: Dictionary = caption.value.duplicate(true)
	checkpoint.reading_session = control.value
	var before: Dictionary = checkpoint.duplicate(true)
	var confirmations: Array[String] = []
	var markers: Array = []
	_bridge.scene_activation_confirmed.connect(func(id: String) -> void: confirmations.append(id))
	_adapter.runtime_signal_event.connect(func(value: Variant) -> void: markers.append(value))
	assert_true(_bridge.stage_scene_reading_restore(checkpoint, "restore.control").ok)
	assert_false(_adapter.has_active_playback())
	assert_true(_bridge.begin_scene_activation("restore.control").ok)
	for frame: int in 30:
		if not confirmations.is_empty(): break
		await get_tree().process_frame
	assert_eq(confirmations, ["restore.control"])
	assert_true(_bridge.validate_scene_activation("restore.control").ok)
	assert_true(_adapter.is_marker_source_held())
	assert_eq(_adapter.scene_control_position_view(_bridge._reading_session).value, control.value)
	assert_eq(_adapter.capture_reading_frontier().value, caption.value.reading_session.frontier,
		"physical predecessor remains distinct from logical control")
	assert_eq(_bridge.capture_reading_checkpoint(false).value, before)
	var event_boundary: Dictionary = _bridge.capture_scene_event_boundary()
	assert_true(event_boundary.ok)
	assert_eq(event_boundary.value.checkpoint, before)
	assert_eq(event_boundary.value.anchor.publication_id, caption.value.reading_session.frontier.publication_id)
	assert_eq(markers, [], "native control signal must never execute during restoration")
	assert_eq(_bridge._reading_session.ledger.snapshot(), control.value.ledger)
	for result: Dictionary in _results:
		assert_true(result.ok)
		assert_true(result.value.get("duplicate", false))
	assert_true(_bridge.begin_scene_activation("restore.control").ok)
	assert_eq(confirmations.size(), 1)
	assert_false(_adapter.scene_control_position_view(session).ok, "foreign session cannot borrow the held proof")
	var retained: Dictionary = _adapter.retain_scene_source(_bridge._reading_session)
	assert_true(retained.ok)
	assert_true(_adapter.validate_scene_source(retained.value, _bridge._reading_session).ok)
	assert_false(_adapter.validate_scene_source(RefCounted.new(), _bridge._reading_session).ok)
	var target_created: Dictionary = BASE.create_session()
	assert_true(target_created.ok)
	var target_session: RefCounted = target_created.value
	assert_true(target_session.restore(control.value, BASE.B).ok)
	assert_true(BASE.enter(target_session, BASE.A, "TEST.native.control.target").ok)
	var target_checkpoint: Dictionary = BASE.checkpoint(target_session)
	assert_true(target_checkpoint.ok)
	var selected: Dictionary = preload("res://scripts/narrative/DialogicEntryManifest.gd").scene_registration()
	assert_true(selected.ok)
	var target := {}
	for row: Dictionary in selected.value.targets:
		if row.target_id == "target_a": target = row.target
	assert_false(target.is_empty())
	var target_proofs: Array[Dictionary] = []
	_adapter.reading_frontier_restored.connect(func(result: Dictionary) -> void:
		target_proofs.append(result.duplicate(true)))
	assert_true(_adapter.install_scene_target(target_session, target_checkpoint.value, target, retained.value).ok)
	# Installation starts an asynchronous native reveal. Await its real completion
	# proof before teardown can clear the runtime beneath the text coroutine.
	for frame: int in 30:
		if not target_proofs.is_empty(): break
		await get_tree().process_frame
	assert_eq(target_proofs.size(), 1, "target must confirm its own native restoration")
	if not target_proofs.is_empty():
		assert_true(target_proofs[0].ok)
		assert_eq(target_proofs[0].get("value"), target_checkpoint.value.reading_session.frontier)
	assert_false(_adapter.is_reading_frontier_restoring())
	assert_eq(_adapter.capture_reading_frontier().value, target_checkpoint.value.reading_session.frontier)
	var native_caption: DialogicTextEvent = _adapter._current_skip_text(true)
	assert_not_null(native_caption)
	if native_caption != null:
		assert_eq(native_caption.state, DialogicTextEvent.States.DONE)
	assert_false(_adapter.validate_scene_source(retained.value, _bridge._reading_session).ok,
		"held predecessor capability is consumed before target callbacks")
	assert_false(_adapter.scene_control_position_view(_bridge._reading_session).ok,
		"replaced native runtime cannot confirm the old control")
	assert_eq(checkpoint, before)


## Real detached TEST admission, using the current Scene frame identity law.
## It supplies no fake historical admissions or native restoration capabilities.
func _compact_source(entry: String, advances: int, held: bool = false) -> Dictionary:
	var created: Dictionary = BASE.create_session()
	assert_true(created.ok)
	if not created.ok: return {}
	var session: RefCounted = created.value
	var occurrence := "TEST.native.compact." + entry
	var context: Dictionary = BASE.frame(entry, occurrence)
	context.transaction_id = occurrence
	context.presentation.fields.admission_receipt_id = occurrence
	assert_true(session.admit_scene(entry, context).ok)
	var allocated: Dictionary = session.ledger.allocate_publication(session.command_id, entry, occurrence)
	assert_true(allocated.ok)
	var first: String = session.entry_program(entry).value.lines[0].line_id
	assert_true(session.ledger.publish_line(session.command_id, allocated.value, entry, first, occurrence).ok)
	for index: int in advances:
		assert_true(BASE.advance_detached(session).ok)
	var saved: Dictionary = BASE.checkpoint(session)
	assert_true(saved.ok)
	if not saved.ok: return {}
	saved.value.frozen_context = context
	saved.value.transaction_id = occurrence
	if held:
		assert_true(BASE.advance_detached(session).ok)
		var control: Dictionary = session.capture({})
		assert_true(control.ok)
		if not control.ok: return {}
		saved.value.reading_session = control.value
	var compact: Dictionary = preload("res://scripts/narrative/SoloReadingSession.gd").project_player_checkpoint(saved.value)
	assert_true(compact.ok, str(compact))
	if not compact.ok: return {}
	return {"source": session, "live": saved.value, "compact": compact.value}


func _assert_full_compact_caption(text: String) -> void:
	assert_not_null(_adapter._caption_event)
	assert_eq(_adapter._caption_event.state, DialogicTextEvent.States.DONE)
	assert_eq(_adapter._caption_event.get_property_translated("text"), text)
	var found := false
	for node: Node in get_tree().get_nodes_in_group("dialogic_dialog_text"):
		if not _viewport.is_ancestor_of(node): continue
		found = true
		assert_eq(node.get_parsed_text(), text)
		assert_eq(node.visible_ratio, 1.0, "full caption is revealed")
		assert_false(node.revealing)
	assert_true(found, "actual native caption node exists")


func test_compact_later_caption_restores_current_publication_without_replay() -> void:
	var fixture := _compact_source(BASE.A, 4)
	if fixture.is_empty(): return
	var compact: Dictionary = fixture.compact
	assert_eq(fixture.live.reading_session.ledger.captions.size(), 1)
	assert_eq(compact.reading_session.schema_version, 7)
	assert_eq(compact.reading_session.captions.size(), 1)
	assert_false(compact.reading_session.has("ledger"))
	assert_false(compact.reading_session.has("next_operation"))
	var before: Dictionary = compact.duplicate(true)
	var confirmations: Array[String] = []
	var markers: Array = []
	_bridge.scene_activation_confirmed.connect(func(id: String) -> void: confirmations.append(id))
	_adapter.runtime_signal_event.connect(func(value: Variant) -> void: markers.append(value))
	var staged: Dictionary = _bridge.stage_scene_reading_restore(compact, "restore.compact.caption")
	assert_true(staged.ok, str(staged))
	if not staged.ok: return
	assert_false(_adapter.has_active_playback())
	assert_true(_bridge.begin_scene_activation("restore.compact.caption").ok)
	for frame: int in 30:
		if not confirmations.is_empty(): break
		await get_tree().process_frame
	assert_eq(confirmations, ["restore.compact.caption"])
	assert_true(_bridge.validate_scene_activation("restore.compact.caption").ok)
	_assert_full_compact_caption("A loop.")
	_bridge.marker_checks = 0
	assert_false(_bridge.can_next_current_line())
	assert_eq(_bridge.marker_checks, 0, "a jump cannot be a pending control")
	var restored: RefCounted = _bridge._reading_session
	var frame: Dictionary = restored.ledger.check_session_view(restored.command_id, restored.latest_entry, restored.scene_occurrence).value
	assert_true(is_same(_bridge._active_entry.frozen_context, frame))
	assert_true(frame.presentation.fields.is_read_only())
	var frontier: Dictionary = _adapter.capture_reading_frontier().value
	assert_eq(frontier, fixture.live.reading_session.frontier)
	assert_true(_bridge.configure_skip_context(get_node("/root/ProfileManager"), &"visited").ok)
	var presented: Dictionary = _bridge.capture_current_line_presentation_frontier()
	assert_true(presented.ok, str(presented))
	if not presented.ok: return
	assert_eq(presented, _bridge._line_presentation_context())
	_adapter.line_reads = 0
	_adapter.publication_checks = 0
	assert_true(_bridge.project_line_controls(presented).current)
	assert_eq(_adapter.publication_checks, 1)
	assert_eq(_adapter.line_reads, 1)
	var original: String = _adapter._caption_publication
	_adapter._caption_publication = "stale"
	assert_false(_bridge.project_line_controls(presented).current)
	_adapter._caption_publication = original
	assert_true(_adapter.set_paused(true).ok)
	assert_true(_adapter.capture_reading_frontier().ok)
	assert_eq(_bridge.capture_current_line_presentation_frontier().get("code"), &"no_current_line")
	assert_eq(_bridge.project_line_controls(presented), {"current": false, "skip": false})
	assert_true(_adapter.set_paused(false).ok)
	assert_true(_bridge.project_line_controls(presented).current)
	assert_eq(restored.ledger.snapshot().captions, fixture.live.reading_session.ledger.captions)
	assert_eq(restored.next_operation, {}, "old traversal retry is not restored")
	assert_eq(_bridge.get_reading_history().value.captions.map(func(row: Dictionary) -> String: return row.line_id),
		["line.scene.test.a.one", "line.scene.test.a.two"], "encountered History retains the opening and deduplicates the loop")
	assert_false(_results.is_empty())
	for result: Dictionary in _results:
		assert_true(result.ok)
		assert_true(result.value.get("duplicate", false), "restoration does not allocate another caption")
	assert_eq(markers, [])
	assert_true(_bridge.begin_scene_activation("restore.compact.caption").ok)
	assert_eq(confirmations.size(), 1)
	assert_eq(compact, before, "restoration leaves player bytes unchanged")


func test_compact_control_restores_full_held_predecessor_without_firing_marker() -> void:
	var fixture := _compact_source(BASE.B, 1, true)
	if fixture.is_empty(): return
	var compact: Dictionary = fixture.compact
	assert_eq(compact.reading_session.boundary, "control")
	assert_eq(compact.reading_session.position_id, "scene.test.b.end")
	assert_false(compact.reading_session.has("ledger"))
	var confirmations: Array[String] = []
	var markers: Array = []
	_bridge.scene_activation_confirmed.connect(func(id: String) -> void: confirmations.append(id))
	_adapter.runtime_signal_event.connect(func(value: Variant) -> void: markers.append(value))
	var staged: Dictionary = _bridge.stage_scene_reading_restore(compact, "restore.compact.control")
	assert_true(staged.ok, str(staged))
	if not staged.ok: return
	assert_false(_adapter.has_active_playback())
	assert_true(_bridge.begin_scene_activation("restore.compact.control").ok)
	for frame: int in 30:
		if not confirmations.is_empty(): break
		await get_tree().process_frame
	assert_eq(confirmations, ["restore.compact.control"])
	assert_true(_bridge.validate_scene_activation("restore.compact.control").ok)
	_assert_full_compact_caption("B second.")
	assert_true(_adapter.is_marker_source_held())
	var restored: RefCounted = _bridge._reading_session
	var held: Dictionary = _adapter.scene_control_position_view(restored)
	assert_true(held.ok)
	assert_eq(held.value.boundary, "control")
	assert_eq(restored.next_operation, {})
	assert_eq(restored.ledger.snapshot().captions, fixture.live.reading_session.ledger.captions)
	assert_false(_adapter.scene_control_position_view(fixture.source).ok, "old owner cannot borrow new native custody")
	var round_trip: Dictionary = preload("res://scripts/narrative/SoloReadingSession.gd").project_player_checkpoint(
		_bridge.capture_reading_checkpoint(false).value)
	assert_true(round_trip.ok)
	assert_eq(round_trip.value, compact)
	for result: Dictionary in _results:
		assert_true(result.ok)
		assert_true(result.value.get("duplicate", false))
	assert_eq(markers, [], "restoration never executes the control signal")
	assert_true(_bridge.begin_scene_activation("restore.compact.control").ok)
	assert_eq(confirmations.size(), 1)


func _restore_counted_control() -> Dictionary:
	var created: Dictionary = BASE.create_session()
	assert_true(created.ok)
	if not created.ok: return {}
	var source: RefCounted = created.value
	assert_true(BASE.enter(source, BASE.B, "TEST.native.projection").ok)
	assert_true(BASE.advance_detached(source).ok)
	var caption: Dictionary = BASE.checkpoint(source)
	assert_true(caption.ok)
	if not caption.ok: return {}
	assert_true(BASE.advance_detached(source).ok)
	var control: Dictionary = source.capture({})
	assert_true(control.ok)
	if not control.ok: return {}
	var checkpoint: Dictionary = caption.value.duplicate(true)
	checkpoint.reading_session = control.value.merged({"next_operation": null}, true)
	assert_true(_bridge.stage_scene_reading_restore(checkpoint, "restore.projection").ok)
	var session := CountingSession.new()
	assert_true(session.configure_scene().ok)
	assert_true(session.restore(checkpoint.reading_session, BASE.B).ok)
	var ledger := CountingLedger.new()
	var saved: Dictionary = checkpoint.reading_session.ledger
	var restored: Dictionary = ledger.restore_scene_snapshot(session.command_id, saved.frozen_context,
		saved, saved.entry_contexts, session._scene_registration)
	assert_true(restored.ok)
	if not restored.ok: return {}
	session.ledger = ledger
	# Instrument the admitted reader before native restoration creates its proof;
	# no test assigns the adapter's held-control or marker-source capabilities.
	_bridge._scene_restore.candidate = session
	_bridge._mutation_gate = GATE.new()
	var continuation := ContinuationProbe.new()
	_bridge._scene_event_context_provider = Callable(continuation, "context")
	var confirmations: Array[String] = []
	_bridge.scene_activation_confirmed.connect(func(id: String) -> void: confirmations.append(id))
	var started: Dictionary = _bridge.begin_scene_activation("restore.projection")
	assert_true(started.ok)
	if not started.ok: return {}
	for frame: int in 30:
		if not confirmations.is_empty(): break
		await get_tree().process_frame
	assert_eq(confirmations, ["restore.projection"])
	if confirmations.is_empty(): return {}
	assert_true(_bridge.validate_scene_activation("restore.projection").ok)
	return {"session": session, "ledger": ledger, "checkpoint": checkpoint, "continuation": continuation}

func test_held_control_projection_is_read_only_and_does_not_capture_or_copy_history() -> void:
	var held: Dictionary = await _restore_counted_control()
	if held.is_empty(): return
	_adapter.projections = 0
	var frontier: Dictionary = _bridge.capture_current_line_presentation_frontier()
	assert_eq(_adapter.projections, 1)
	assert_true(frontier.ok)
	if not frontier.ok: return
	assert_eq(frontier.value.kind, "scene_optional_control")
	assert_false(frontier.value.has("reading"), "rendering identity does not expose complete Reading5")
	assert_eq(_bridge.capture_scene_optional_frontier(), frontier,
		"full action admission returns the same presentation identity")
	var before: Dictionary = held.ledger.snapshot()
	var publications := _results.size()
	held.session.captures = 0
	held.ledger.snapshots = 0
	for query: int in 20:
		assert_true(_adapter.project_scene_control_frontier(held.session).ok)
		assert_eq(_bridge.capture_current_line_presentation_frontier(), frontier)
		assert_eq(_bridge.project_line_controls(frontier), {"current": true, "skip": _bridge.can_skip_current_line()})
		assert_true(_bridge.can_next_current_line())
		assert_true(_bridge.can_capture_reading_checkpoint())
	assert_eq(held.session.captures, 0, "passive projection never performs full reading validation")
	assert_eq(held.ledger.snapshots, 0, "passive projection never copies accumulated History")
	assert_eq(_results.size(), publications)
	assert_eq(held.ledger.snapshot(), before)
	assert_true(frontier.value.is_read_only())
	assert_true(frontier.value.native.frontier.is_read_only())
	assert_eq(_bridge.capture_current_line_presentation_frontier(), frontier)

func test_held_control_projection_refuses_replaced_session_and_stale_native_source() -> void:
	var held: Dictionary = await _restore_counted_control()
	if held.is_empty(): return
	var frontier: Dictionary = _bridge.capture_current_line_presentation_frontier()
	assert_true(frontier.ok)
	if not frontier.ok: return
	var active: Dictionary = _bridge._active_entry
	_bridge._active_entry = active.merged({"frozen_context": active.frozen_context.duplicate(true)}, true)
	assert_true(_bridge.can_capture_reading_checkpoint(), "a separately allocated matching frame is admitted")
	_bridge._active_entry = active
	var foreign: Dictionary = BASE.create_session()
	assert_true(foreign.ok)
	if not foreign.ok: return
	assert_true(foreign.value.restore(held.checkpoint.reading_session, BASE.B).ok)
	assert_false(_adapter.project_scene_control_frontier(foreign.value).ok)
	_bridge._reading_session = foreign.value
	assert_false(_bridge.project_line_controls(frontier).current)
	assert_false(_bridge.can_next_current_line())
	assert_false(_bridge.can_capture_reading_checkpoint())
	_bridge._reading_session = held.session
	var retained_ledger: NarrativeCaptionLedger = held.session.ledger
	held.session.ledger = foreign.value.ledger
	assert_false(_adapter.project_scene_control_frontier(held.session).ok)
	held.session.ledger = retained_ledger
	var index := _runtime.current_event_idx
	_runtime.current_event_idx = index + 1
	assert_eq(_bridge.capture_current_line_presentation_frontier().code, &"scene_challenge_control_required")
	assert_false(_bridge.can_next_current_line())
	assert_false(_bridge.can_capture_reading_checkpoint())
	assert_false((await _bridge.request_next(frontier)).ok, "a retained UI token cannot advance a replaced source")
	assert_eq(held.continuation.calls, 0)
	_runtime.current_event_idx = index
	var retained_frontier: Dictionary = _adapter._caption_restore_frontier
	_adapter._caption_restore_frontier = {"line_id": _adapter._caption_line}
	assert_false(_adapter.project_scene_control_frontier(held.session).ok)
	assert_false(_adapter.can_capture_reading_frontier())
	_adapter._caption_restore_frontier = retained_frontier
	assert_true(_adapter.project_scene_control_frontier(held.session).ok)
	var generation: int = _adapter._runtime_generation
	_adapter._runtime_generation = generation + 1
	assert_false(_adapter.project_scene_control_frontier(held.session).ok)
	_adapter._runtime_generation = generation
	var execution: int = _adapter._caption_event._execution_generation
	_adapter._caption_event._execution_generation = execution + 1
	assert_false(_adapter.project_scene_control_frontier(held.session).ok)
	_adapter._caption_event._execution_generation = execution
	var marker: DialogicLabelEvent = _runtime.current_timeline_events[int(_adapter._scene_control_restore.native_index)] as DialogicLabelEvent
	assert_not_null(marker)
	if marker != null:
		var marker_name: String = marker.name
		var marker_text: String = marker.event_node_as_text
		marker.name = "TEST.changed.control"
		marker.event_node_as_text = "label TEST.changed.control"
		assert_false(_adapter.project_scene_control_frontier(held.session).ok)
		assert_false(_bridge.can_next_current_line())
		marker.name = marker_name
		marker.event_node_as_text = marker_text
	assert_eq(_bridge.capture_current_line_presentation_frontier(), frontier)
	assert_eq(_bridge.capture_reading_checkpoint(false).value, held.checkpoint)

func test_held_control_actions_revalidate_history_and_preserve_read_only_custody() -> void:
	var held: Dictionary = await _restore_counted_control()
	if held.is_empty(): return
	held.session.captures = 0
	held.ledger.snapshots = 0
	var captures: int = _bridge.checkpoint_captures
	assert_true(_bridge.capture_scene_challenge_control().ok)
	assert_eq(_bridge.checkpoint_captures, captures, "Challenge admission only needs the held marker")
	var view := _adapter.scene_control_position_view(held.session)
	assert_true(view.ok)
	assert_true(view.value.is_read_only())
	assert_true(view.value.ledger.captions.is_read_only())
	assert_true(is_same(view.value, _adapter.scene_control_position_view(held.session).value))
	var saved: Dictionary = _bridge.capture_reading_checkpoint(false).value
	assert_true(saved.frozen_context.presentation.fields.is_read_only())
	assert_same(saved.reading_session, view.value)
	assert_eq(_bridge.capture_reading_checkpoint(false).value, held.checkpoint)
	assert_eq(view.value, held.checkpoint.reading_session)
	assert_eq(held.session.captures, 0, "control capture validates live identity without rebuilding history")
	assert_eq(held.ledger.snapshots, 0, "held marker checks reuse immutable history")
	var frontier: Dictionary = _bridge.capture_current_line_presentation_frontier()
	assert_true(frontier.ok)
	if not frontier.ok: return
	var history: Dictionary = _bridge.get_reading_history()
	assert_true(history.ok)
	var projections: int = _bridge.history_projections
	var source: Dictionary = _bridge.get_reading_history_source()
	assert_eq(_bridge.history_projections, projections, "admission does not reconstruct captions")
	assert_eq(source, {"ok": true, "value": {"session_id": history.value.session_id, "frontier": history.value.frontier}})
	var handle := {"generation": 1, "handle_id": "TEST.control.pause",
		"holder": &"control_projection_test", "reason": &"universal_pause"}
	assert_true(_bridge.begin_suspend(handle).ok)
	assert_true(_runtime.paused)
	assert_false(_bridge.can_next_current_line())
	assert_false(_bridge.capture_scene_optional_frontier().ok)
	assert_true(_bridge.can_capture_reading_checkpoint())
	assert_eq(_bridge.capture_reading_checkpoint(false).value, held.checkpoint)
	assert_eq(_bridge.get_reading_history(), history)
	assert_eq(_bridge.get_reading_history_source(), source)
	var paused_index := _runtime.current_event_idx
	_runtime.current_event_idx = paused_index + 1
	assert_false(_bridge.can_capture_reading_checkpoint())
	assert_false(_bridge.capture_reading_checkpoint(false).ok)
	assert_false(_bridge.get_reading_history().ok)
	assert_false(_bridge.get_reading_history_source().ok)
	_runtime.current_event_idx = paused_index
	assert_true(_bridge.resume(handle).ok)
	assert_true(_bridge.hold_computer_captions(self).ok)
	assert_true(_bridge.is_computer_caption_held())
	assert_false(_bridge.can_next_current_line())
	assert_false(_bridge.capture_scene_optional_frontier().ok)
	assert_eq(_bridge.capture_reading_checkpoint(false).value, held.checkpoint)
	assert_true(_bridge.release_computer_captions(self).ok)
	var gate: RefCounted = _bridge._mutation_gate
	var lease: Dictionary = gate.acquire(&"causal_transaction")
	assert_true(lease.ok)
	if not lease.ok: return
	assert_false(_bridge.can_next_current_line())
	assert_false(_bridge.capture_scene_optional_frontier().ok)
	assert_eq(_bridge.capture_current_line_presentation_frontier(), frontier)
	assert_true(gate.release(&"causal_transaction", lease.value.token).ok)
	assert_true(_bridge.can_next_current_line())
	assert_true(held.ledger._sequence.is_read_only())
	assert_eq(_bridge.capture_reading_checkpoint(false).value, held.checkpoint)
	assert_eq(_bridge.get_reading_history(), history)
	assert_eq(_bridge.capture_scene_optional_frontier(), frontier)
	assert_eq(held.continuation.calls, 0)


func _settle() -> void:
	for frame: int in 6: await get_tree().process_frame


