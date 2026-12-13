extends "res://addons/gut/test.gd"
## Injected view-only integration: real physical/Profile owners behind a TEST
## command adapter and native SubViewport input. This does not prove production
## Bridge binding, captions, computer custody, durable Save9, or rendered acceptance.

const PANEL := preload("res://scripts/ui/SceneChallengePanel.gd")
const FIXTURE := preload("res://tests/support/SceneChallengeFixture.gd")
const INPUT_FIXTURE := preload("res://tests/support/MinesweeperInputFixture.gd")

class InjectedPort extends RefCounted:
	var fixture: RefCounted
	var calls: Array[Dictionary] = []
	var pulls := 0
	var refuse_pull := false
	var refuse_action := false
	var malformed := false
	var malformed_host := "canonical_solo"
	func pull_scene_panel(command: Dictionary) -> Dictionary:
		pulls += 1
		if command != fixture.command: return {"ok": false, "code": &"TEST.command_mismatch"}
		if refuse_pull: return {"ok": false, "code": &"TEST.pull_refused"}
		if malformed: return {"ok": true, "value": {"host": malformed_host, "board": {}, "actions": []}}
		return fixture.owner.pull_scene_panel(fixture.token)
	func dispatch_scene_panel_action(command: Dictionary, action: String, index: int, revision: int) -> Dictionary:
		calls.append({"command": command.duplicate(true), "action": action, "index": index, "revision": revision})
		if command != fixture.command: return {"ok": false, "code": &"TEST.command_mismatch"}
		if refuse_action: return {"ok": false, "code": &"TEST.action_refused"}
		return fixture.owner.dispatch_scene_panel_action(fixture.token, action, index, revision)

var _fixture: RefCounted
var _inputs: RefCounted
var _port: InjectedPort
var _panel: Control
var _viewport: SubViewport

func before_each() -> void:
	_fixture = FIXTURE.new()
	assert_true(_fixture.setup("TEST.scene.panel").ok)
	var mines: Array = []
	for index in 33: mines.append(index)
	mines.append_array([288, 289, 307])
	_fixture.generation.arm_materialize({"schema_version": 1, "width": 18, "height": 18,
		"mine_indices": mines, "mine_count": 36})
	assert_true(_fixture.begin().ok)
	_inputs = INPUT_FIXTURE.new()
	_port = InjectedPort.new()
	_port.fixture = _fixture
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1280, 720)
	_viewport.handle_input_locally = true
	add_child(_viewport)
	_panel = PANEL.new()
	_viewport.add_child(_panel)
	assert_true(_inputs.bind_grid(_panel.worksheet.grid, _viewport))
	assert_true(_panel.bind(_port, _fixture.command))
	assert_true(_panel.open_panel())
	await get_tree().process_frame

func after_each() -> void:
	if is_instance_valid(_viewport): _viewport.free()
	await get_tree().process_frame
	if _inputs != null: _inputs.restore_map()
	if _fixture != null: _fixture.dispose()

func _pointer(index: int, pressed: bool) -> void:
	var cell: Control = _panel.worksheet.grid.cell_nodes[index]
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = cell.get_global_transform_with_canvas() * (cell.size / 2.0)
	event.pressed = pressed
	_viewport.push_input(event, true)

func _click(index: int) -> void:
	_pointer(index, true)
	_pointer(index, false)

func test_debug_first_reveal_prepares_only_while_the_panel_can_interact() -> void:
	_fixture.state.inventory = {"debug_key": 1}
	assert_true(_panel.worksheet.set_always_fit(true))
	_click(200)
	assert_eq(_panel.public_view.phase, "preparing")
	if _panel.public_view.phase != "preparing": return
	_panel.set_interaction_blocked(true)
	await get_tree().process_frame
	await get_tree().process_frame
	_panel.close_panel()
	_panel.set_interaction_blocked(false)
	await get_tree().process_frame
	assert_eq(_port.calls.size(), 1)
	assert_true(_panel.open_panel())
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false
	assert_eq(_port.calls.size(), 1)
	for frame in 300:
		var calls_before := _port.calls.size()
		await get_tree().process_frame
		assert_lte(_port.calls.size() - calls_before, 1)
		if _panel.public_view.phase != "preparing": break
	assert_true(_panel.public_view.phase in ["active", "terminal"])
	assert_gt(_port.calls.size(), 1)
	if _fixture.record().board != null: assert_has(_fixture.record().board.revealed_indices, 200)

func test_opening_and_refreshing_present_unstarted_owner_board_without_start() -> void:
	assert_eq(_panel.public_view.phase, "never_started")
	assert_eq(_panel.public_view.actions, ["reveal"])
	assert_eq(_panel.worksheet.grid.projection.revision, 0)
	assert_eq(_panel.worksheet.grid.cell_nodes.size(), 18 * 18)
	assert_eq(_panel.public_view.host, "canonical_solo")
	assert_true(_panel.refresh())
	assert_true(_fixture.record().is_empty())
	assert_true(_port.calls.is_empty())
	assert_true(_fixture.authority.checkpoints.is_empty())
	assert_eq(_fixture.state.effects, 0)

func test_modes_rules_and_view_preferences_do_not_start_or_dispatch() -> void:
	_panel.dock.action_requested.emit(&"flag")
	assert_eq(_panel.worksheet.grid.mode, &"flag")
	_panel.dock.action_requested.emit(&"drag")
	assert_eq(_panel.worksheet.grid.mode, &"drag")
	assert_true(_panel.worksheet.set_always_fit(true))
	_panel.dock.action_requested.emit(&"rules")
	assert_not_null(_panel.worksheet.information_sheet)
	_panel.worksheet.information_sheet.return_button.pressed.emit()
	assert_null(_panel.worksheet.information_sheet)
	assert_eq(_panel.worksheet.grid.mode, &"drag")
	assert_true(_port.calls.is_empty())
	assert_true(_fixture.record().is_empty())

func test_native_grid_press_forwards_exact_command_and_release_does_not_repeat() -> void:
	assert_true(_panel.worksheet.set_always_fit(true))
	var pulls_before := _port.pulls
	_pointer(200, true)
	assert_eq(_port.calls.size(), 1, "The shared mouse grid accepts Reveal on press.")
	_pointer(200, false)
	assert_eq(_port.calls.size(), 1)
	if _port.calls.size() != 1: return
	assert_eq(_port.calls[0], {"command": _fixture.command, "action": "reveal", "index": 200, "revision": 0})
	assert_gt(_port.pulls, pulls_before, "Dispatch response has no panel host; refresh uses the public pull.")
	assert_false(_fixture.record().is_empty())
	assert_eq(_panel.public_view.host, "canonical_solo")
	assert_eq(_fixture.state.effects, 0)

func test_blocked_pointer_cannot_start_or_replay_after_unblocking() -> void:
	assert_true(_panel.worksheet.set_always_fit(true))
	_panel.set_interaction_blocked(true)
	_pointer(200, true)
	_panel.dock.action_requested.emit(&"flag")
	assert_eq(_panel.worksheet.grid.mode, &"reveal")
	_panel.worksheet.cell_action_requested.emit(&"reveal", 200, 0)
	assert_true(_port.calls.is_empty())
	assert_true(_fixture.record().is_empty())
	_panel.set_interaction_blocked(false)
	_pointer(200, false)
	await get_tree().process_frame
	assert_true(_port.calls.is_empty(), "Unblocking cannot replay the cancelled press.")

func test_refused_pull_retains_display_but_removes_input_until_successful_refresh() -> void:
	var before: Dictionary = _panel.worksheet.grid.projection.duplicate(true)
	_port.refuse_pull = true
	watch_signals(_panel)
	assert_false(_panel.refresh())
	assert_signal_emitted_with_parameters(_panel, "presentation_failed", [&"TEST.pull_refused"])
	_panel.worksheet.cell_action_requested.emit(&"reveal", 200, 0)
	assert_true(_port.calls.is_empty())
	assert_eq(_panel.worksheet.grid.projection, before)
	_port.refuse_pull = false
	assert_true(_panel.refresh())
	assert_true(_fixture.record().is_empty())

func test_invalid_boards_preserve_current_grid_and_host_controls() -> void:
	var grid: Control = _panel.worksheet.grid
	var accepted: Dictionary = grid.projection
	var view: Dictionary = _panel.public_view
	var theme_before: Theme = _panel.home_button.theme
	_port.malformed = true
	for host: String in ["canonical_solo", "canonical_pair"]:
		_port.malformed_host = host
		assert_false(_panel.refresh())
		assert_same(grid.projection, accepted)
		assert_same(_panel.public_view, view)
		assert_same(_panel.home_button.theme, theme_before)
		assert_same(_panel.dock.buttons.flag.get_parent(), _panel.toolbar)
		assert_eq(_panel._host, "canonical_solo")
	_port.malformed = false
	assert_true(_panel.refresh())

func test_malformed_pull_and_refused_action_fail_closed_without_starting() -> void:
	_port.malformed = true
	assert_false(_panel.refresh())
	_panel.worksheet.cell_action_requested.emit(&"reveal", 200, 0)
	assert_true(_port.calls.is_empty())
	_port.malformed = false
	assert_true(_panel.refresh())
	_port.refuse_action = true
	_panel.worksheet.cell_action_requested.emit(&"reveal", 200, 0)
	assert_eq(_port.calls.size(), 1)
	_panel.worksheet.cell_action_requested.emit(&"reveal", 201, 0)
	assert_eq(_port.calls.size(), 1, "Failure disables later actions.")
	assert_true(_fixture.record().is_empty())

func test_close_and_reopen_preserve_projection_mode_and_absence_without_dispatch() -> void:
	_panel.dock.action_requested.emit(&"drag")
	var before: Dictionary = _panel.worksheet.grid.projection.duplicate(true)
	_panel.close_panel()
	assert_false(_panel.is_visible_in_tree())
	_panel.worksheet.cell_action_requested.emit(&"reveal", 200, 0)
	assert_true(_port.calls.is_empty())
	assert_true(_panel.open_panel())
	assert_eq(_panel.worksheet.grid.projection, before)
	assert_eq(_panel.worksheet.grid.mode, &"drag")
	assert_true(_fixture.record().is_empty())
	assert_true(_port.calls.is_empty())

func test_started_board_reopens_from_owner_and_fixed_chrome_has_no_start_or_new_board() -> void:
	_panel.worksheet.cell_action_requested.emit(&"reveal", 323, 0)
	assert_eq(_port.calls.size(), 1)
	assert_eq(_fixture.record().phase, "active")
	var before: Dictionary = _panel.worksheet.grid.projection.duplicate(true)
	_panel.close_panel()
	assert_true(_panel.open_panel())
	assert_eq(_panel.worksheet.grid.projection, before)
	assert_eq(_port.calls.size(), 1)
	assert_eq(_panel.size, Vector2(960, 656))
	assert_lte(_panel.toolbar.position.y + _panel.toolbar.size.y, 656.0)
	assert_eq(_panel.toolbar.get_child(0), _panel.home_button)
	assert_eq(_panel.worksheet.view_controls.get_parent(), _panel.toolbar)
	assert_false(_panel.dock.buttons.has("start"))
	assert_false(_panel.dock.buttons.has("new_board"))

func test_pause_is_retired_even_after_pull_refusal() -> void:
	assert_false(_panel.has_signal("pause_requested"))
	assert_false(_panel.dock.buttons.pause.visible)
	_port.refuse_pull = true
	assert_false(_panel.refresh())
	assert_false(_panel.dock.buttons.pause.visible)
	_panel.dock.action_requested.emit(&"pause")
	assert_true(_port.calls.is_empty())

func test_shared_toolbar_fits_localized_large_type_and_reconfiguration() -> void:
	for locale: String in ["en", "zh-HK", "zh-CN", "ja", "ko"]:
		for percent: int in [100, 125, 150]:
			assert_true(_panel.configure_scene(locale, percent, true))
			await get_tree().process_frame
			await get_tree().process_frame
			assert_eq(_panel.toolbar.get_child(0), _panel.home_button)
			assert_eq(_panel.toolbar.get_child(1), _panel.dock.buttons.flag)
			assert_eq(_panel.toolbar.get_child(2), _panel.dock.buttons.drag)
			for child: Control in _panel.toolbar.get_children():
				assert_true(_panel.get_global_rect().encloses(child.get_global_rect()), locale + str(percent) + child.name)
			assert_true(_panel.toolbar.get_global_rect().encloses(_panel.worksheet.zoom_controls[1].get_global_rect()))

func test_unchanged_presentation_keeps_controls_and_rechecks_owner() -> void:
	assert_true(_panel.configure_scene("en", 125, true))
	var flag_button: Button = _panel.dock.buttons.flag
	var theme: Theme = _panel.worksheet.theme
	var pulls := _port.pulls
	_panel.close_panel()
	assert_true(_panel.configure_scene("en", 125, true))
	assert_eq(_port.pulls, pulls + 1)
	assert_true(_panel.open_panel())
	assert_same(_panel.dock.buttons.flag, flag_button)
	assert_same(_panel.worksheet.theme, theme)
	_port.refuse_pull = true
	assert_false(_panel.configure_scene("en", 125, true))
	assert_true(_panel.home_button.disabled)
	_port.refuse_pull = false
	assert_true(_panel.configure_scene("en", 125, true, &"midnight", true))
	assert_ne(_panel.worksheet.theme, theme)
	assert_false(_panel.home_button.disabled)
	assert_true(_port.calls.is_empty())

func test_record_validation_rechecks_command_and_mutable_children() -> void:
	_panel.worksheet.cell_action_requested.emit(&"reveal", 323, 0)
	var owner: RefCounted = _fixture.owner
	var record: Dictionary = owner._record
	assert_true(record.is_read_only())
	assert_true(owner._valid_record(record, _fixture.command))
	var other_command: Dictionary = _fixture.command.duplicate(true)
	other_command.command_sha256 = "0".repeat(64)
	assert_false(owner._valid_record(record, other_command))
	var shallow: Dictionary = record.duplicate(true)
	var indices: Array = shallow.board.mine_indices
	shallow.board.make_read_only()
	shallow.make_read_only()
	assert_true(owner._valid_record(shallow, _fixture.command))
	indices.append(-1)
	assert_false(owner._valid_record(shallow, _fixture.command))
	assert_true(owner._valid_record(record, _fixture.command))
