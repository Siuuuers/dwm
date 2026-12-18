extends "res://addons/gut/test.gd"

# RED-first via dynamic load (dwm-p2r.8, Plan-05 Task 2 Step 2.1). Proves only the physically
# audited signals/methods are connected/called, connections are made once, a missing subsystem
# returns a safe error, and no complete addon state is serialized.

const ADAPTER_PATH := "res://scripts/narrative/DialogicRuntimeAdapter.gd"
const FAKE := preload("res://tests/support/FakeDialogicRuntime.gd")

var _adapter_script: GDScript

class NoStartRuntime extends FAKE:
	func start(_timeline: Variant, _label_or_idx: Variant = "") -> Object:
		calls.append("refused_start")
		return null

class ReadyLayoutNoStartRuntime extends FAKE:
	var layout: Node
	func start(_timeline: Variant, _label_or_idx: Variant = "") -> Object:
		return layout

class PartialQualifiedRuntime extends FAKE:
	signal timeline_started_with_generation(generation: int, request_id: String)
	signal timeline_ended_with_generation(generation: int)


func before_all() -> void:
	if ResourceLoader.exists(ADAPTER_PATH, "Script"):
		_adapter_script = load(ADAPTER_PATH)


func _new_adapter() -> Object:
	return _adapter_script.new()


func test_adapter_script_exists() -> void:
	assert_true(ResourceLoader.exists(ADAPTER_PATH, "Script"), "missing %s" % ADAPTER_PATH)


func test_bind_connects_audited_signals_once() -> void:
	if _adapter_script == null:
		return
	var fake: Node = autofree(FAKE.new())
	var adapter: Object = _new_adapter()
	assert_true(adapter.bind_runtime(fake).get("ok", false), "first bind ok")
	assert_true(adapter.bind_runtime(fake).get("ok", false), "idempotent re-bind to same runtime")
	for signal_name in ["timeline_started", "timeline_ended", "event_handled", "signal_event"]:
		assert_eq(fake.get_signal_connection_list(signal_name).size(), 1, "exactly one connection for " + signal_name)


func test_bind_rejects_missing_text_subsystem() -> void:
	if _adapter_script == null:
		return
	var fake: Node = autofree(FAKE.new(false, true))
	var result: Dictionary = _new_adapter().bind_runtime(fake)
	assert_false(result.get("ok", false), "missing Text must reject")
	assert_eq(str(result.get("code")), "missing_subsystem", "safe error code")


func test_bind_rejects_missing_choices_subsystem() -> void:
	if _adapter_script == null:
		return
	var fake: Node = autofree(FAKE.new(true, false))
	assert_false(_new_adapter().bind_runtime(fake).get("ok", false), "missing Choices must reject")


func test_bind_rejects_null_runtime() -> void:
	if _adapter_script == null:
		return
	assert_false(_new_adapter().bind_runtime(null).get("ok", false), "null runtime must reject")


func test_bind_rejects_partial_qualified_lifecycle_without_query_methods() -> void:
	var fake: Node = autofree(PartialQualifiedRuntime.new())
	var result: Dictionary = _new_adapter().bind_runtime(fake)
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"invalid_runtime")


func test_start_timeline_orders_clear_reapply_then_start() -> void:
	if _adapter_script == null:
		return
	var fake: Node = autofree(FAKE.new())
	var adapter: Object = _new_adapter()
	adapter.bind_runtime(fake)
	var snapshots: Array = []
	adapter.preference_reapply_requested.connect(func() -> void: snapshots.append(fake.calls.duplicate()))
	var result: Dictionary = adapter.start_timeline("res://tests/fixtures/dialogic/phase2r_contract_fixture.dtl", 0)
	assert_true(result.get("ok", false), str(result))
	assert_eq(snapshots.size(), 1, "reapply fires exactly once")
	assert_eq(snapshots[0], ["clear:1"], "reapply fires after clear and before start")
	assert_eq(fake.calls, ["clear:1", "start:res://tests/fixtures/dialogic/phase2r_contract_fixture.dtl:0"], "clear then start")


func test_capture_checkpoint_never_serializes_full_state() -> void:
	if _adapter_script == null:
		return
	var fake: Node = autofree(FAKE.new())
	var adapter: Object = _new_adapter()
	adapter.bind_runtime(fake)
	adapter.start_timeline("res://x.dtl", 0)
	var captured: Dictionary = adapter.capture_checkpoint()
	assert_true(captured.get("ok", false), str(captured))
	assert_eq(fake.full_state_reads(), 0, "adapter must never call get_full_state")
	assert_true(captured["value"]["timeline_active"], "timeline active after start")


func test_runtime_start_refusal_does_not_leave_admission_occupied() -> void:
	var fake: Node = autofree(NoStartRuntime.new())
	var adapter: Object = _new_adapter()
	assert_true(adapter.bind_runtime(fake).get("ok",false))
	assert_false(adapter.start_timeline("res://refused.dtl").get("ok",true))
	assert_false(adapter.has_active_playback())
	assert_null(fake.current_timeline)


func test_ready_layout_without_timeline_is_removed_after_failed_start() -> void:
	var fake: Node = autofree(ReadyLayoutNoStartRuntime.new())
	fake.layout = Node.new()
	add_child(fake.layout)
	var layout: Node = fake.layout
	var adapter: Object = _new_adapter()
	assert_true(adapter.bind_runtime(fake).get("ok",false))
	assert_false(adapter.start_timeline("res://refused.dtl").get("ok",true))
	assert_false(adapter.has_active_playback())
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(layout), "failed startup leaves no mounted layout")


func test_reentrant_cancel_before_native_start_cannot_be_overwritten_by_startup() -> void:
	var fake: Node = autofree(FAKE.new())
	var adapter: Object = _new_adapter()
	assert_true(adapter.bind_runtime(fake).get("ok",false))
	adapter.preference_reapply_requested.connect(adapter.halt_with_error.bind({"code":"fixture_cancel"}))
	assert_false(adapter.start_timeline("res://cancelled.dtl").get("ok",true))
	assert_eq(fake.calls,["clear:1"],"cancelled startup never reaches the native start call")
	assert_false(adapter.has_active_playback())
	assert_null(fake.current_timeline)
	var retained: WeakRef = weakref(adapter)
	adapter = null
	assert_null(retained.get_ref(), "Cancellation must release the adapter")


func test_capture_and_restore_state_roundtrip() -> void:
	if _adapter_script == null:
		return
	var fake: Node = autofree(FAKE.new())
	var adapter: Object = _new_adapter()
	adapter.bind_runtime(fake)
	adapter.start_timeline("res://x.dtl", 0)
	var backup: Dictionary = adapter.capture_restore_state()
	assert_true(backup.get("ok", false), str(backup))
	assert_true(adapter.restore_captured_state(backup["value"]["backup"]).get("ok", false), "restore ok")


func test_halt_ends_timeline() -> void:
	if _adapter_script == null:
		return
	var fake: Node = autofree(FAKE.new())
	var adapter: Object = _new_adapter()
	adapter.bind_runtime(fake)
	adapter.start_timeline("res://x.dtl", 0)
	adapter.halt_with_error({"reason": "bad_event"})
	assert_true("end_timeline:true" in fake.calls, "halt ends the timeline")


func _held_control_fixture() -> Dictionary:
	var bundle: Dictionary = preload("res://scripts/validation/StrictJson.gd").parse_object(
		FileAccess.get_file_as_string("res://tests/fixtures/dialogic/scene_reading_registration.json")).value
	var labels: Array = []
	var path := ""
	var markers: Array = []
	for entry: Dictionary in bundle.entry_manifest.entries:
		labels.append(entry.entry_id)
		if entry.entry_id == "scene.test.b": path = entry.locators.en.path
	for programme: Dictionary in bundle.scene_programme.entries:
		if programme.entry_id == "scene.test.b": markers = programme.markers
	var compiled: Dictionary = _adapter_script.compile_scene_programme(path, "scene.test.b", labels, markers)
	assert_true(compiled.ok)
	var index := -1
	for i: int in range(compiled.value.nodes.size()):
		if compiled.value.nodes[i].kind == "control": index = i
	return {"compiled": compiled.value, "markers": markers, "index": index}


func test_held_control_authored_predecessor_needs_no_saved_history() -> void:
	var fixture := _held_control_fixture()
	var result: Dictionary = _adapter_script._scene_control_authored_predecessor(
		fixture.index, fixture.compiled, fixture.markers)
	assert_true(result.ok)
	assert_eq(result.value.index, fixture.index - 1)
	assert_eq(result.value.line_id, "line.scene.test.b.two")
	assert_true(is_same(result.value.marker, fixture.markers[0]), "the registration owns the authored marker")


func test_held_control_authored_predecessor_refuses_wrong_position_and_marker() -> void:
	var fixture := _held_control_fixture()
	for index: int in [-1, 0, fixture.compiled.nodes.size()]:
		assert_false(_adapter_script._scene_control_authored_predecessor(index, fixture.compiled, fixture.markers).ok)
	for field: String in ["marker_id", "after_line_id"]:
		var markers: Array = fixture.markers.duplicate(true)
		markers[0][field] = "foreign"
		assert_false(_adapter_script._scene_control_authored_predecessor(fixture.index, fixture.compiled, markers).ok, field)
	for field: String in ["kind", "next"]:
		var compiled: Dictionary = fixture.compiled.duplicate(true)
		compiled.nodes[fixture.index - 1][field] = "jump" if field == "kind" else 0
		assert_false(_adapter_script._scene_control_authored_predecessor(fixture.index, compiled, fixture.markers).ok, field)


func test_held_control_live_predecessor_still_binds_latest_publication() -> void:
	var fixture := _held_control_fixture()
	var saved := {"boundary": "control", "program_index": fixture.index,
		"occurrence_id": "occurrence.one", "entry_id": "scene.test.b",
		"ledger": {"captions": [{"occurrence_id": "occurrence.one", "publication_id": "caption:7",
			"beat": {"owning_entry_id": "scene.test.b", "line_id": "line.scene.test.b.two"}}]}}
	var result: Dictionary = _adapter_script._scene_control_predecessor(saved, fixture.compiled, fixture.markers)
	assert_true(result.ok)
	assert_eq(result.value.frontier, {"line_id": "line.scene.test.b.two", "publication_id": "caption:7"})
	for field: String in ["occurrence_id", "owning_entry_id", "line_id"]:
		var changed: Dictionary = saved.duplicate(true)
		var row: Dictionary = changed.ledger.captions.back()
		if field == "occurrence_id": row[field] = "foreign"
		else: row.beat[field] = "foreign"
		assert_false(_adapter_script._scene_control_predecessor(changed, fixture.compiled, fixture.markers).ok, field)
	saved.ledger.captions.append({"occurrence_id": "occurrence.one", "publication_id": "caption:8",
		"beat": {"owning_entry_id": "scene.test.b", "line_id": "line.scene.test.b.one"}})
	assert_false(_adapter_script._scene_control_predecessor(saved, fixture.compiled, fixture.markers).ok,
		"an earlier matching publication cannot replace the latest caption")
	saved.ledger.captions.clear()
	assert_false(_adapter_script._scene_control_predecessor(saved, fixture.compiled, fixture.markers).ok)


func test_single_skip_line_tracks_changed_text_and_newline_policy() -> void:
	var adapter := _new_adapter()
	var event := DialogicTextEvent.new()
	for text in ["", "A single line", "A single line", " \t", "one[n]two", "one[n+]two", "one[note]", ""]:
		event.text = text
		assert_eq(adapter._is_single_skip_line(event), text in ["A single line", "one[note]"], text)
	var setting := "dialogic/text/split_at_new_lines"
	var original: Variant = ProjectSettings.get_setting(setting, null)
	event.text = "one\ntwo"
	for split in [false, true, false]:
		ProjectSettings.set_setting(setting, split)
		assert_eq(adapter._is_single_skip_line(event), not split)
	ProjectSettings.set_setting(setting, original)


func test_authored_line_id_requires_one_segment_in_the_current_text_key() -> void:
	var adapter := _new_adapter()
	var event := DialogicTextEvent.new()
	assert_eq(adapter._authored_line_id(null), "")
	for id in ["line.Day1.one", "line.猫", "line/sub", "", "line.Day1.two"]:
		event._translation_id = id
		assert_eq(adapter._authored_line_id(event), "" if id.contains("/") else id)
	event.event_name = "Other"
	assert_eq(adapter._authored_line_id(event), "")
