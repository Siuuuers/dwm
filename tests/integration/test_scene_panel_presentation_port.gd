extends "res://addons/gut/test.gd"
## Real presentation/physical/Profile owners with injected scene authority and
## checkpoint storage. This is adapter integration, not Bootstrap or disk proof.
const FIXTURE := preload("res://tests/support/SceneChallengeFixture.gd")
const PORT := preload("res://scripts/application/run/DatingPresentationPort.gd")
const PANEL := preload("res://scripts/ui/SceneChallengePanel.gd")

var _fixture: RefCounted
var _port: RefCounted
var _command: Dictionary

func before_each() -> void:
	_fixture = FIXTURE.new()
	assert_true(_fixture.setup("TEST.scene.panel.port").ok)
	_port = PORT.new()
	assert_true(_port.configure(_fixture.owner).ok)
	var admitted: Dictionary = _port.begin(_fixture.command)
	assert_true(admitted.ok)
	_command = admitted.value.presentation_command

func after_each() -> void:
	_fixture.dispose()

func test_admission_and_preview_are_write_free_and_start_is_refused() -> void:
	var view: Dictionary = _port.pull_scene_panel(_command)
	assert_true(view.ok)
	assert_eq(view.value.actions, ["reveal"])
	assert_eq(view.value.host, "canonical_solo")
	assert_false(_port.dispatch_scene_panel_action(_command, "start", -1, 0).ok)
	assert_false(_port.dispatch_scene_panel_action(_command, "flag", 323, 0).ok)
	assert_false(_port.dispatch_scene_panel_action(_command, "reveal", 324, 0).ok)
	assert_true(_fixture.record().is_empty())
	assert_true(_fixture.authority.checkpoints.is_empty())

func test_unissued_and_altered_commands_cannot_reach_first_reveal() -> void:
	assert_false(_port.pull_scene_panel(_fixture.command).ok)
	var altered := _command.duplicate(true)
	altered.physical_token += ".altered"
	assert_false(_port.dispatch_scene_panel_action(altered, "reveal", 323, 0).ok)
	altered = _command.duplicate(true)
	altered.context.scene_occurrence += ".altered"
	assert_false(_port.pull_scene_panel(altered).ok)
	assert_false(_port.dispatch_scene_panel_action(altered, "reveal", 323, 0).ok)
	assert_true(_fixture.record().is_empty())
	assert_true(_fixture.authority.checkpoints.is_empty())

func test_first_reveal_duplicate_and_reopen_preserve_authoritative_board() -> void:
	var started: Dictionary = _port.dispatch_scene_panel_action(_command, "reveal", 323, 0)
	assert_true(started.ok)
	var before: Dictionary = _fixture.record().duplicate(true)
	var checkpoints: int = _fixture.authority.checkpoints.size()
	assert_false(before.is_empty())
	assert_true(_port.dispatch_scene_panel_action(_command, "reveal", 323, 0).ok)
	assert_eq(_fixture.record(), before)
	assert_eq(_fixture.authority.checkpoints.size(), checkpoints)
	assert_true(_port.begin(_fixture.command).ok)
	assert_true(_port.pull_scene_panel(_command).ok)
	assert_eq(_fixture.record(), before)
	assert_eq(_fixture.authority.checkpoints.size(), checkpoints)
	assert_eq(_fixture.state.effects, 0)

func test_panel_uses_real_trusted_port_and_reopens_without_repeating_reveal() -> void:
	var panel := PANEL.new()
	add_child(panel)
	assert_true(panel.bind(_port, _command))
	assert_true(panel.open_panel())
	assert_true(_fixture.record().is_empty())
	panel.worksheet.cell_action_requested.emit(&"reveal", 323, 0)
	assert_false(_fixture.record().is_empty())
	var before: Dictionary = panel.public_view.duplicate(true)
	var checkpoints: int = _fixture.authority.checkpoints.size()
	panel.close_panel()
	assert_true(panel.open_panel())
	assert_eq(panel.public_view, before)
	assert_eq(_fixture.authority.checkpoints.size(), checkpoints)
	panel.free()

func test_pulls_validate_authoritative_adjacency_and_detach_public_cells() -> void:
	assert_true(_port.dispatch_scene_panel_action(_command, "reveal", 323, 0).ok)
	var first: Dictionary = _port.pull_scene_panel(_command)
	assert_true(first.ok)
	var cells: Array = first.value.board.cells
	var expected: Dictionary = cells[0].duplicate(true)
	cells[0].mark = "incorrect_flag"
	cells[0].actions.append("invalid")
	var second: Dictionary = _port.pull_scene_panel(_command)
	assert_true(second.ok)
	assert_eq(second.value.board.cells[0], expected)
	var invalid: Dictionary = _fixture.owner._record.duplicate(true)
	invalid.board.adjacency_counts[0] = 9
	_fixture.owner._record = invalid
	var rejected: Dictionary = _port.pull_scene_panel(_command)
	assert_false(rejected.ok)
	assert_eq(rejected.code, &"scene_challenge_record_invalid")

func test_selected_cell_dispatch_returns_complete_boards_and_refuses_unavailable_actions() -> void:
	var first: Dictionary = _port.dispatch_scene_panel_action(_command, "reveal", 36, 0)
	assert_true(first.ok)
	if not first.ok: return
	var board: Dictionary = first.value.board
	assert_eq(board.cells.size(), 324)
	assert_eq(board.cells[36].actions, ["chord"])
	var duplicate: Dictionary = _port.dispatch_scene_panel_action(_command, "reveal", 36, 0)
	assert_true(duplicate.ok)
	assert_eq(duplicate.value.board, board)
	var checkpoints: int = _fixture.authority.checkpoints.size()
	for index: int in [-1, 324, 36]:
		var refused: Dictionary = _port.dispatch_scene_panel_action(_command, "flag", index, board.revision)
		assert_false(refused.ok)
		assert_eq(refused.code, &"dating_challenge_action_unavailable")
	assert_eq(_fixture.authority.checkpoints.size(), checkpoints)
	var flagged: Dictionary = _port.dispatch_scene_panel_action(_command, "flag", 0, board.revision)
	assert_true(flagged.ok)
	if not flagged.ok: return
	assert_eq(flagged.value.board.cells[0].actions, ["unflag"])
	assert_eq(board.cells[0].actions, ["reveal", "flag"])
	var unflagged: Dictionary = _port.dispatch_scene_panel_action(_command, "unflag", 0, flagged.value.revision)
	assert_true(unflagged.ok)
	if unflagged.ok: assert_eq(unflagged.value.board.cells[0].actions, ["reveal", "flag"])

func test_panel_keeps_frozen_boards_and_updates_flag_accessibility() -> void:
	var panel := PANEL.new()
	add_child_autofree(panel)
	assert_true(panel.bind(_port, _command))
	assert_true(panel.open_panel())
	var preview: Dictionary = panel.public_view.board
	assert_true(preview.is_read_only())
	assert_true(preview.cells.is_read_only())
	assert_true(preview.cells[0].is_read_only())
	assert_true(preview.cells[0].actions.is_read_only())
	var started: Dictionary = _port.dispatch_scene_panel_action(_command, "reveal", 36, 0)
	assert_true(started.ok)
	if not started.ok: return
	assert_true(panel.refresh())
	var active: Dictionary = panel.public_view.board
	assert_true(active.is_read_only())
	assert_eq(preview.cells[0].actions, ["reveal"])
	var cell: Control = panel.worksheet.grid.cell_nodes[0]
	assert_eq(cell.accessibility_name, "")
	for action: String in ["flag", "unflag"]:
		var result: Dictionary = _port.dispatch_scene_panel_action(_command, action, 0, panel.public_view.board.revision)
		assert_true(result.ok)
		if not result.ok: return
		assert_true(panel.refresh())
		assert_eq(panel.public_view.board, result.value.board)
		assert_same(cell.public_cell, panel.public_view.board.cells[0])
		assert_true(cell.public_cell.actions.is_read_only())
		assert_eq(cell.accessibility_name, "Flag" if action == "flag" else "")
		assert_eq(active.cells[0].mark, "none")
	var altered := _command.duplicate(true)
	altered.physical_token += ".other"
	assert_eq(_port.pull_scene_panel_view(altered).code, &"presentation_command_conflict")

func test_submit_omits_cells_and_preserves_command_and_revision_checks() -> void:
	var altered := _command.duplicate(true)
	altered.physical_token += ".other"
	assert_eq(_port.submit_scene_panel_action(altered, "reveal", 36, 0).code, &"presentation_command_conflict")
	for attempt in 2:
		var result: Dictionary = _port.submit_scene_panel_action(_command, "reveal", 36, 0)
		assert_true(result.ok)
		if not result.ok: return
		assert_null(result.value.board)
		assert_eq(_fixture.authority.checkpoints.size(), 1)
	var view: Dictionary = _port.pull_scene_panel_view(_command)
	assert_true(view.ok)
	if not view.ok: return
	assert_true(view.value.board.cells.is_read_only())
	assert_false(_port.submit_scene_panel_action(_command, "flag", 0, view.value.revision + 1).ok)
	assert_eq(_fixture.authority.checkpoints.size(), 1)
	var flagged: Dictionary = _port.dispatch_scene_panel_action(_command, "flag", 0, view.value.revision)
	assert_true(flagged.ok)
	if flagged.ok: assert_eq(flagged.value.board.cells[0].mark, "flag")

func test_mounted_action_rechecks_authority_after_transaction_release() -> void:
	var panel := PANEL.new()
	add_child_autofree(panel)
	assert_true(panel.bind(_port, _command))
	assert_true(panel.open_panel())
	var preview: Dictionary = panel.public_view.board
	watch_signals(panel)
	_fixture.gate.transaction_released.connect(func(): _fixture.authority.presentation_held = true, CONNECT_ONE_SHOT)
	panel.worksheet.cell_action_requested.emit(&"reveal", 36, 0)
	assert_eq(_fixture.authority.checkpoints.size(), 1)
	assert_signal_emitted_with_parameters(panel, "presentation_failed", [&"event_presentation_held"])
	assert_same(panel.public_view.board, preview)
	assert_true(panel.home_button.disabled)
	_fixture.authority.presentation_held = false
	assert_true(panel.refresh())
	assert_eq(panel.public_view.phase, "active")
	assert_eq(panel.public_view.board.cells[36].face, "revealed")
	assert_eq(_fixture.authority.checkpoints.size(), 1)


func test_flags_hide_mines_until_the_terminal_projection() -> void:
	var view: Dictionary = _port.dispatch_scene_panel_action(_command, "reveal", 36, 0)
	assert_true(view.ok)
	if not view.ok: return
	var board: Dictionary = _fixture.record().board
	var mines: Array = board.mine_indices
	var safe := -1
	for cell: Dictionary in view.value.board.cells:
		if cell.face == "covered" and not mines.has(cell.index):
			safe = cell.index
			break
	assert_gte(safe, 0)
	if safe < 0: return
	for index: int in [mines[0], safe]:
		view = _port.dispatch_scene_panel_action(_command, "flag", index, view.value.revision)
		assert_true(view.ok)
		if not view.ok: return
	var active: Array = view.value.board.cells
	assert_eq(active[mines[0]].mark, "flag")
	assert_eq(active[safe].mark, "flag")
	assert_eq(active[mines[1]].face, "covered")
	view = _port.dispatch_scene_panel_action(_command, "reveal", mines[1], view.value.revision)
	assert_true(view.ok)
	if not view.ok: return
	var terminal: Array = view.value.board.cells
	assert_eq(terminal[mines[0]].mark, "correct_flag")
	assert_eq(terminal[safe].mark, "incorrect_flag")
	assert_eq(terminal[mines[1]].mark, "exploded")
	assert_eq(terminal[mines[2]].mark, "mine")
	assert_eq(active[mines[0]].mark, "flag")
