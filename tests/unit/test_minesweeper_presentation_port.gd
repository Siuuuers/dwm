extends GutTest

const INPUT_FIXTURE := preload("res://tests/support/MinesweeperInputFixture.gd")
var _input_fixture: RefCounted


const PORT := preload("res://scripts/application/minesweeper/MinesweeperPresentationPort.gd")
const GRID := preload("res://scripts/ui/minesweeper/MinesweeperGrid.gd")
const WORKSHEET := preload("res://scripts/ui/minesweeper/MinesweeperWorksheet.gd")
const COORDINATOR := preload("res://tests/support/retained/LegacyMinesweeperRoundCoordinator.gd")
const STATE_PORT := preload("res://tests/support/FakeDesktopBoardStatePort.gd")
const CHECKPOINT_PORT := preload("res://tests/support/FakeMinesweeperCheckpointPort.gd")
const GENERATION_PORT := preload("res://tests/support/FakeMinesweeperGenerationPort.gd")
const ISSUER := preload("res://scripts/application/desktop/DesktopIdentityNonceIssuer.gd")
const ROOT_STORE := preload("res://tests/support/FakeDesktopIssuerRootStore.gd")

class TerminalSettlementOwner:
	const REDUCER := preload("res://scripts/domain/minesweeper/MinesweeperBoardReducer.gd")
	var completion_calls: Array[Dictionary] = []
	var _snapshot: Dictionary

	func _init() -> void:
		var revealed: Dictionary = REDUCER.first_reveal({
			"schema_version": 1, "width": 3, "height": 3,
			"mine_indices": [1], "mine_count": 1,
		}, 0)
		_snapshot = {
			"schema_version": 1, "phase": "ACTIVE_VISIBLE", "revision": 1,
			"identity": {"run_id": "run-ui", "branch_id": "branch-ui",
				"desktop_timeline_generation": 1, "causal_day_instance": "day-ui",
				"app_round_ordinal": 1},
			"candidate": null,
			"board": {"board": revealed["value"]["board"],
				"paid_start_receipt": {"receipt_id": "paid-ui"}},
			"settlement": null, "command_receipts": {}, "terminal_receipts": {},
		}

	func read_state() -> Dictionary:
		return {"ok": true, "code": &"ok", "value": _snapshot.duplicate(true), "receipt": {}}

	func get_entry_context(difficulty_id: String) -> Dictionary:
		return {"ok": true, "code": &"ok", "value": {
			"identity": _snapshot["identity"], "revision": int(_snapshot["revision"]),
			"difficulty_id": difficulty_id, "eligible": false,
		}, "receipt": {}}

	func reveal(request: Dictionary) -> Dictionary:
		var reduced: Dictionary = REDUCER.reveal(
			_snapshot["board"]["board"], int(request["cell_index"]), str(request["transaction_id"]))
		if not reduced.get("ok", false):
			return reduced
		_snapshot["board"]["board"] = reduced["value"]["board"]
		_snapshot["revision"] = int(_snapshot["revision"]) + 1
		return {"ok": true, "code": &"ok", "value": {}, "receipt": {}}

	func set_flag(_request: Dictionary) -> Dictionary:
		return {"ok": false, "code": &"unused", "message": "", "details": {}}

	func chord(_request: Dictionary) -> Dictionary:
		return {"ok": false, "code": &"unused", "message": "", "details": {}}

	func complete_round(request: Dictionary) -> Dictionary:
		completion_calls.append(request.duplicate(true))
		if completion_calls.size() == 1:
			return {"ok": false, "code": &"temporary_settlement_failure", "message": "", "details": {}}
		_snapshot = {
			"schema_version": 1, "phase": "NONE", "revision": int(_snapshot["revision"]) + 1,
			"identity": null, "candidate": null, "board": null, "settlement": null,
			"command_receipts": {}, "terminal_receipts": {},
		}
		return {"ok": true, "code": &"action_consequence_accepted", "value": {}, "receipt": {}}

class SharedSnapshotOwner extends TerminalSettlementOwner:
	var can_replace := true
	func get_configuration_context() -> Dictionary:
		return {"ok": true, "value": {
			"phase": _snapshot.phase, "identity": _snapshot.identity, "revision": _snapshot.revision,
			"difficulty_id": "beginner", "difficulty_enabled": [],
			"new_board_enabled": can_replace, "settled_inspection": false,
		}}
	func read_state() -> Dictionary:
		return {"ok": true, "value": _snapshot}

class PreparationOwner extends TerminalSettlementOwner:
	var preparation_action := "begin"
	var preparation_calls: Array[Dictionary] = []
	var fail_preparation := true
	var entry_identity := {"run_id":"run-preparation","branch_id":"branch-preparation",
		"desktop_timeline_generation":1,"causal_day_instance":"day-preparation","app_round_ordinal":1}
	func _init() -> void:
		_snapshot = {"schema_version":1,"phase":"NONE","revision":0,"identity":null,
			"candidate":null,"board":null,"settlement":null,"command_receipts":{},"terminal_receipts":{}}
	func get_entry_context(difficulty: String) -> Dictionary:
		return {"ok":true,"value":{"identity":entry_identity.duplicate(true),"revision":_snapshot.revision,
			"difficulty_id":difficulty,"eligible":true}}
	func get_preparation_context() -> Dictionary:
		return {"ok":true,"value":{"action":preparation_action,"difficulty_id":"beginner",
			"identity":entry_identity.duplicate(true),"revision":_snapshot.revision}}
	func begin_debug_preparation(request: Dictionary) -> Dictionary:
		preparation_calls.append(request.duplicate(true))
		if fail_preparation: return {"ok":false,"code":&"injected_preparation_failure"}
		preparation_action = "none"
		return {"ok":true}
	func run_debug_preparation_slice(request: Dictionary) -> Dictionary:
		return begin_debug_preparation(request)

var coordinator
var issuer
var root_store
var port
var state_port
var generation


func before_each() -> void:
	_input_fixture = INPUT_FIXTURE.new()
	root_store = ROOT_STORE.new("42".repeat(32), 1)
	issuer = ISSUER.new()
	issuer.configure(root_store)
	state_port = STATE_PORT.new()
	state_port.identity_issuer = issuer
	generation = GENERATION_PORT.new()
	generation.arm_materialize({"schema_version": 1, "width": 3, "height": 3,
		"mine_indices": [1], "mine_count": 1})
	coordinator = COORDINATOR.new()
	assert_true(coordinator.configure(state_port, CHECKPOINT_PORT.new(), generation, issuer).ok)
	port = PORT.new()
	assert_true(port.configure(coordinator, issuer).ok)


func test_pull_exposes_only_public_projection_and_pre_reveal_flag_action() -> void:
	var pulled: Dictionary = port.pull("beginner")
	assert_true(pulled.ok)
	assert_eq(pulled.keys(), ["ok", "code", "value"])
	assert_eq(pulled.value.keys(), ["width", "height", "revision", "mine_estimate", "terminal", "custody", "cells"])
	assert_eq(pulled.value.cells[0].actions, ["reveal", "flag"])
	assert_false(pulled.value.has("identity"))
	assert_true(pulled.value.is_read_only())
	assert_true(pulled.value.cells.is_read_only())
	assert_true(pulled.value.cells[0].is_read_only())
	assert_true(pulled.value.cells[0].actions.is_read_only())
	var stale := (pulled.value as Dictionary).duplicate()
	stale.revision += 1
	assert_eq(port.get_configuration(stale).code, &"stale_minesweeper_presentation")


func test_repeated_pull_requires_a_deeply_frozen_active_snapshot() -> void:
	var owner := SharedSnapshotOwner.new()
	var isolated := PORT.new()
	assert_true(isolated.configure(owner, issuer).ok)
	owner._snapshot = owner._snapshot.duplicate(true)
	var board: Dictionary = owner._snapshot.board.board
	owner._snapshot.make_read_only()
	var first := isolated.pull("beginner")
	assert_true(first.ok)
	board.mine_count = -1
	assert_false(isolated.pull("beginner").ok)
	board.mine_count = 1
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(owner._snapshot, true)
	var active := isolated.pull("beginner")
	assert_true(active.ok)
	assert_true(isolated.get_configuration(active.value).value.new_board_enabled)
	owner.can_replace = false
	assert_true(is_same(active.value, isolated.pull("beginner").value))
	assert_false(isolated.get_configuration(active.value).value.new_board_enabled)
	owner._snapshot = owner._snapshot.duplicate(true)
	owner._snapshot.board.board.mine_count = -1
	assert_false(isolated.pull("beginner").ok)


func test_valid_first_reveal_and_active_flag_use_real_coordinator_and_issuer() -> void:
	var first: Dictionary = port.pull("beginner")
	var after_reveal: Dictionary = port.dispatch("reveal", 0, first.value.revision)
	assert_true(after_reveal.ok, JSON.stringify(after_reveal))
	assert_eq(after_reveal.value.width, 3)
	assert_eq(after_reveal.value.revision, 1)
	assert_eq(after_reveal.value.cells[2].actions, ["reveal", "flag"])
	var after_flag: Dictionary = port.dispatch("flag", 2, after_reveal.value.revision)
	assert_true(after_flag.ok, JSON.stringify(after_flag))
	assert_eq(after_flag.value.revision, 2)
	assert_eq(after_flag.value.cells[2].mark, "flag")
	assert_eq(after_flag.value.cells[2].actions, ["unflag"])


func test_accepted_routine_context_is_exactly_projection_bound_detached_and_ephemeral() -> void:
	var first: Dictionary = port.pull("beginner")
	var after_reveal: Dictionary = port.dispatch("reveal", 0, first.value.revision)
	assert_true(after_reveal.ok, JSON.stringify(after_reveal))
	assert_false(port.get_accepted_routine_context(after_reveal.value).ok,
		"First Reveal deliberately keeps the established full refresh path.")
	var after_flag: Dictionary = port.dispatch("flag", 2, after_reveal.value.revision)
	assert_true(after_flag.ok, JSON.stringify(after_flag))
	var context: Dictionary = port.get_accepted_routine_context(after_flag.value)
	assert_true(context.ok, JSON.stringify(context))
	assert_eq(context.value.keys(), ["difficulty", "foresight", "no_flag", "configuration"])
	assert_eq(context.value.difficulty, "beginner")
	assert_eq(context.value.foresight, 150)
	assert_eq(context.value.no_flag, "lost")
	assert_eq(context.value.configuration.keys(), ["difficulty_enabled", "new_board_enabled"])
	assert_false(JSON.stringify(context).contains("identity"))
	assert_false(JSON.stringify(context).contains("mine_indices"))

	context.value.no_flag = "intact"
	assert_true(context.value.configuration.difficulty_enabled.is_read_only())
	assert_false(port.get_accepted_routine_context(after_flag.value).ok,
		"The post-command owner comparison consumes its retained private snapshot.")
	var after_unflag: Dictionary = port.dispatch("unflag", 2, after_flag.value.revision)
	assert_true(after_unflag.ok, JSON.stringify(after_unflag))
	var detached: Dictionary = port.get_accepted_routine_context(after_unflag.value)
	assert_true(detached.ok)
	assert_eq(detached.value.no_flag, "lost")
	assert_eq(detached.value.configuration.difficulty_enabled,
		["beginner", "intermediate", "expert"])
	var after_reflag: Dictionary = port.dispatch("flag", 2, after_unflag.value.revision)
	assert_true(after_reflag.ok, JSON.stringify(after_reflag))
	var stale: Dictionary = after_reflag.value.duplicate(true)
	stale.revision += 1
	assert_false(port.get_accepted_routine_context(stale).ok,
		"A caller cannot attach retained facts to another public projection.")
	assert_true(port.pull("beginner").ok)
	assert_false(port.get_accepted_routine_context(after_reflag.value).ok,
		"A later owner adoption retires the one-command presentation handoff.")


func test_real_grid_routes_keyboard_and_pointer_actions_through_port_and_coordinator() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(512,512)
	add_child_autofree(viewport)
	var grid: Control = GRID.new()
	viewport.add_child(grid)
	assert_true(_input_fixture.bind_grid(grid,viewport))
	assert_true(grid.configure())
	var initial: Dictionary = port.pull("beginner")
	assert_true(initial.ok, JSON.stringify(initial))
	assert_true(grid.present(initial.value))
	assert_eq(grid.focused_index, 0)

	var dispatched: Array[Dictionary] = []
	grid.cell_action_requested.connect(func(action: StringName, index: int, revision: int) -> void:
		var result: Dictionary = port.dispatch(String(action),index,revision)
		dispatched.append(result)
		if result.get("ok",false): assert_true(grid.present(result.value))
	)
	grid.grab_focus()
	await get_tree().process_frame
	assert_same(viewport.gui_get_focus_owner(),grid)

	var enter: InputEventKey = InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.keycode = KEY_ENTER
	enter.pressed = true
	viewport.push_input(enter,true)
	await get_tree().process_frame
	assert_eq(dispatched.size(), 1)
	if dispatched.size() != 1: return
	assert_true(dispatched[0].ok, JSON.stringify(dispatched[0]))
	assert_eq(grid.projection.revision, 1)
	_assert_public_grid_projection(grid.projection)
	var enter_release: InputEventKey = InputEventKey.new()
	enter_release.physical_keycode = KEY_ENTER
	enter_release.keycode = KEY_ENTER
	enter_release.pressed = false
	viewport.push_input(enter_release,true)
	await get_tree().process_frame

	var cell_two_center := Vector2(122,26)
	var right_down: InputEventMouseButton = InputEventMouseButton.new()
	right_down.button_index = MOUSE_BUTTON_RIGHT
	right_down.position = cell_two_center
	right_down.pressed = true
	viewport.push_input(right_down,true)
	await get_tree().process_frame
	assert_eq(dispatched.size(), 2, "dwm-634.1: the press itself dispatches the Flag")
	assert_eq(grid.get("_held_index"), -1, "the publication that follows a press cancels the contact")
	var right_up: InputEventMouseButton = InputEventMouseButton.new()
	right_up.button_index = MOUSE_BUTTON_RIGHT
	right_up.position = cell_two_center
	right_up.pressed = false
	viewport.push_input(right_up,true)
	await get_tree().process_frame
	assert_eq(dispatched.size(), 2)
	if dispatched.size() != 2: return
	assert_true(dispatched[1].ok, JSON.stringify(dispatched[1]))
	assert_eq(grid.projection.revision, 2)
	assert_eq(grid.projection.cells[2].mark, "flag")
	_assert_public_grid_projection(grid.projection)
	var owner_board: Dictionary = coordinator.get_state().value.board.board
	assert_true((owner_board.flagged_indices as Array).has(2))


func test_real_worksheet_long_press_routes_one_public_flag_command_end_to_end() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1024,720)
	add_child_autofree(viewport)
	var worksheet: Control = WORKSHEET.new()
	viewport.add_child(worksheet)
	assert_true(_input_fixture.bind_grid(worksheet.grid,viewport))
	assert_true(worksheet.configure())
	var initial: Dictionary = port.pull("beginner")
	assert_true(initial.ok, JSON.stringify(initial))
	assert_true(worksheet.present(initial.value))
	var after_reveal: Dictionary = port.dispatch("reveal",0,initial.value.revision)
	assert_true(after_reveal.ok, JSON.stringify(after_reveal))
	assert_true(worksheet.present(after_reveal.value))
	assert_eq(worksheet.grid.projection.revision,1)
	worksheet.grid.set_process(false)

	var dispatched: Array[Dictionary] = []
	worksheet.cell_action_requested.connect(func(action: StringName, index: int, revision: int) -> void:
		var result: Dictionary = port.dispatch(String(action),index,revision)
		dispatched.append(result)
		if result.get("ok",false): assert_true(worksheet.present(result.value))
	)
	var counter_before_touch: int = root_store.next_counter
	var revision_before_touch: int = coordinator.get_state().value.revision
	var cell_two_center: Vector2 = worksheet.grid.position+Vector2(122,26)*worksheet.grid.scale
	# This native ScreenTouch route does not establish pen or platform event-synthesis behavior.
	var touch_down: InputEventScreenTouch = InputEventScreenTouch.new()
	touch_down.index = 4
	touch_down.position = cell_two_center
	touch_down.pressed = true
	viewport.push_input(touch_down,true)
	await get_tree().process_frame
	assert_eq(worksheet.grid.get("_touch_id"),4)
	assert_eq(worksheet.grid.get("_touch_index"),2)
	worksheet.grid._update_long_press(worksheet.grid._long_press_at_usec - 1000)
	assert_eq(dispatched.size(),0)
	assert_eq(root_store.next_counter,counter_before_touch)
	worksheet.grid._update_long_press(worksheet.grid._long_press_at_usec)
	assert_eq(dispatched.size(),1)
	if dispatched.size() != 1: return
	assert_true(dispatched[0].ok,JSON.stringify(dispatched[0]))
	assert_eq(worksheet.grid.projection.revision,revision_before_touch+1)
	assert_eq(coordinator.get_state().value.revision,revision_before_touch+1)
	assert_eq(root_store.next_counter,counter_before_touch+1)
	assert_eq(worksheet.grid.projection.cells[2].mark,"flag")
	_assert_public_grid_projection(worksheet.grid.projection)
	var owner_board: Dictionary = coordinator.get_state().value.board.board
	assert_true((owner_board.flagged_indices as Array).has(2))

	var shortcut := InputEventKey.new()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = cell_two_center
	viewport.push_input(wheel,true)
	wheel.position = Vector2(4,4)
	viewport.push_input(wheel,true)
	assert_true(worksheet.grid.has_held_touch(),"Wheel on the board or fit-axis blank well cannot clear the touch release gate.")
	shortcut.keycode = KEY_F
	shortcut.physical_keycode = KEY_F
	shortcut.pressed = true
	viewport.push_input(shortcut,true)
	var confirm := InputEventKey.new()
	confirm.keycode = KEY_ENTER
	confirm.physical_keycode = KEY_ENTER
	confirm.pressed = true
	viewport.push_input(confirm,true)
	assert_eq(worksheet.grid.mode,&"reveal","Mode shortcuts cannot clear a held finger's activation gate.")
	assert_eq(dispatched.size(),1,"F then Enter cannot issue Unflag before the long-press finger lifts.")
	assert_eq(root_store.next_counter,counter_before_touch+1)
	confirm.pressed = false
	viewport.push_input(confirm,true)
	var touch_up: InputEventScreenTouch = touch_down.duplicate()
	touch_up.pressed = false
	viewport.push_input(touch_up,true)
	await get_tree().process_frame
	assert_eq(worksheet.grid.get("_touch_id"),-1)
	assert_eq(dispatched.size(),1,"Touch release after long press cannot Reveal or Unflag.")
	assert_eq(root_store.next_counter,counter_before_touch+1)
	var emulated_down: InputEventMouseButton = InputEventMouseButton.new()
	emulated_down.device = -1
	emulated_down.button_index = MOUSE_BUTTON_LEFT
	emulated_down.position = cell_two_center
	emulated_down.pressed = true
	viewport.push_input(emulated_down,true)
	var emulated_up: InputEventMouseButton = emulated_down.duplicate()
	emulated_up.pressed = false
	viewport.push_input(emulated_up,true)
	await get_tree().process_frame
	assert_eq(dispatched.size(),1,"Emulated mouse follow-up cannot duplicate the touch gesture.")
	assert_eq(root_store.next_counter,counter_before_touch+1)
	assert_eq(worksheet.grid.projection.revision,revision_before_touch+1)
	# Prove the earlier held-touch refusal used a live mapped action. The same
	# shortcut works after all contacts release, without another board command.
	shortcut.pressed = false
	viewport.push_input(shortcut,true)
	shortcut.pressed = true
	viewport.push_input(shortcut,true)
	assert_eq(worksheet.grid.mode,&"flag")
	assert_eq(dispatched.size(),1)
	assert_eq(root_store.next_counter,counter_before_touch+1)
	shortcut.pressed = false
	viewport.push_input(shortcut,true)


func test_unconfigured_invalid_and_stale_actions_allocate_nothing() -> void:
	var unconfigured := PORT.new()
	assert_eq(unconfigured.dispatch("reveal", 0, 0).code, &"minesweeper_presentation_unavailable")
	var pulled: Dictionary = port.pull("beginner")
	var before: int = root_store.next_counter
	assert_eq(port.dispatch("chord", 0, pulled.value.revision).code, &"minesweeper_action_not_available")
	assert_eq(port.dispatch("reveal", -1, pulled.value.revision).code, &"minesweeper_action_not_available")
	assert_eq(port.dispatch("reveal", 0, pulled.value.revision + 1).code, &"stale_minesweeper_presentation")
	assert_eq(root_store.next_counter, before)


func test_same_revision_with_changed_full_identity_is_stale_before_allocation() -> void:
	var pulled: Dictionary = port.pull("beginner")
	var snapshot: Dictionary = coordinator.get_state().value
	var entry: Dictionary = coordinator.get_entry_context("beginner").value
	# NONE has no retained identity, so change the prospective owner identity at its actual source.
	var state_source: Object = coordinator.get("_state_port")
	state_source.branch_id = str(entry.identity.branch_id) + "-changed"
	var before: int = root_store.next_counter
	var refused: Dictionary = port.dispatch("reveal", 0, pulled.value.revision)
	assert_eq(refused.code, &"stale_minesweeper_presentation")
	assert_eq(root_store.next_counter, before)
	assert_eq(snapshot.revision, pulled.value.revision)


func test_replaying_an_old_public_revision_does_not_allocate_twice() -> void:
	var pulled: Dictionary = port.pull("beginner")
	assert_true(port.dispatch("reveal", 0, pulled.value.revision).ok)
	var after_first: int = root_store.next_counter
	assert_eq(port.dispatch("reveal", 0, pulled.value.revision).code, &"stale_minesweeper_presentation")
	assert_eq(root_store.next_counter, after_first)


func test_live_entry_eligibility_is_rechecked_before_allocation() -> void:
	var pulled: Dictionary = port.pull("beginner")
	state_port.motivation = 0
	var before: int = root_store.next_counter
	var refused: Dictionary = port.dispatch("reveal", 0, pulled.value.revision)
	assert_eq(refused.code, &"minesweeper_action_not_available")
	assert_eq(root_store.next_counter, before)
	assert_true(refused.has("value"))
	assert_eq(refused.value.cells[0].actions, ["flag"])


func test_prepared_round_refuses_a_stale_caller_difficulty() -> void:
	state_port.generation_capabilities = ["first_cell_safe", "forced_no_guess"]
	var context: Dictionary = coordinator.get_entry_context("beginner").value
	var begin_tx := _issue_transaction()
	assert_true(coordinator.begin_debug_preparation({
		"transaction_id": begin_tx.id, "transaction_issuer_receipt": begin_tx.receipt,
		"expected_identity": context.identity, "expected_revision": context.revision,
		"difficulty_id": "beginner",
	}).ok)
	var search_slices: Array[Dictionary] = [{"done": true, "layout": {"schema_version": 1,
		"width": 3, "height": 3, "mine_indices": [1], "mine_count": 1},
		"forced_cell": 0, "proof_sha256": null}]
	generation.arm_search_slices(search_slices)
	var slice_tx := _issue_transaction()
	assert_true(coordinator.run_debug_preparation_slice({
		"transaction_id": slice_tx.id, "transaction_issuer_receipt": slice_tx.receipt,
		"expected_identity": context.identity, "expected_revision": 1,
	}).ok)
	var before: int = root_store.next_counter
	assert_eq(port.pull("expert").code, &"minesweeper_presentation_unavailable")
	assert_eq(root_store.next_counter, before)


func test_owner_refusal_is_sanitized_and_refreshes_the_public_projection() -> void:
	var pulled: Dictionary = port.pull("beginner")
	generation.arm_materialize({"schema_version": 1, "width": 2, "height": 2,
		"mine_indices": [1], "mine_count": 1})
	var refused: Dictionary = port.dispatch("reveal", 0, pulled.value.revision)
	assert_false(refused.ok)
	assert_eq(refused.code, &"minesweeper_command_refused")
	assert_true(refused.has("value"))
	assert_eq(refused.value, port.pull("beginner").value)
	assert_false(JSON.stringify(refused).contains("layout_dimensions_mismatch"))
	assert_false(JSON.stringify(refused).contains("mine_indices"))


func test_terminal_action_settles_once_and_pull_retries_the_same_request_without_losing_projection() -> void:
	var settlement_owner := TerminalSettlementOwner.new()
	var settlement_port := PORT.new()
	assert_true(settlement_port.configure(settlement_owner, issuer).get("ok", false))
	var active: Dictionary = settlement_port.pull("beginner")
	var counter_before := int(root_store.next_counter)

	var terminal_command: Dictionary = settlement_port.dispatch("reveal", 1, active["value"]["revision"])
	assert_true(terminal_command.get("ok", false), JSON.stringify(terminal_command))
	assert_eq(terminal_command.get("code"), &"minesweeper_settlement_pending",
		"dwm-634.1: the terminal board is published before settlement runs")
	assert_true(bool(terminal_command["value"]["terminal"]))
	assert_true(bool(terminal_command["value"]["custody"]), "an unsettled terminal board stays under custody")
	assert_eq(settlement_owner.completion_calls.size(), 0, "nothing settles inside the click")
	assert_true(settlement_port.has_pending_settlement())
	var first_attempt: Dictionary = settlement_port.settle_pending()
	assert_false(first_attempt.get("ok", true))
	assert_eq(first_attempt.get("code"), &"minesweeper_settlement_refused")
	assert_true(bool(first_attempt["value"]["terminal"]))
	assert_false(settlement_port.has_pending_settlement(), "a refused settlement keeps its request, not the deferral")
	assert_eq(settlement_owner.completion_calls.size(), 1)
	assert_eq(settlement_owner.completion_calls[0].keys(),
		["transaction_id", "transaction_issuer_receipt", "expected_identity", "expected_revision"])
	assert_eq(root_store.next_counter, counter_before + 2,
		"the board command and first settlement each allocate once")

	var retried: Dictionary = settlement_port.pull("beginner")
	assert_true(retried.get("ok", false), JSON.stringify(retried))
	assert_true(bool(retried["value"]["terminal"]),
		"the accepted settlement must not replace the just-rendered terminal projection")
	assert_eq(settlement_owner.completion_calls.size(), 2)
	assert_eq(settlement_owner.completion_calls[1], settlement_owner.completion_calls[0],
		"a transient settlement retry reuses its transaction and cannot repeat rewards")
	assert_eq(root_store.next_counter, counter_before + 2,
		"retrying a terminal settlement allocates no second settlement identity")

func _issue_transaction() -> Dictionary:
	var issued: Dictionary = issuer.issue(&"transaction_id")
	return {"id": str(issued.value.token), "receipt": issued.value.issuer_receipt}


func _assert_public_grid_projection(value: Dictionary) -> void:
	assert_true(value.is_read_only())
	assert_true(value.cells.is_read_only())
	assert_eq(value.keys(), ["width", "height", "revision", "mine_estimate", "terminal", "custody", "cells"])
	for cell: Dictionary in value.cells:
		assert_true(cell.is_read_only())
		assert_true(cell.actions.is_read_only())
		assert_eq(cell.keys(), ["index", "face", "mark", "number", "bracketed", "inspectable", "pressable", "actions"])
	var encoded: String = JSON.stringify(value)
	for private_key: String in ["mine_indices", "adjacency_counts", "identity", "receipt"]:
		assert_false(encoded.contains(private_key), private_key)


func test_foreground_suspends_and_resumes_real_board_without_spending_or_regenerating() -> void:
	var initial: Dictionary = port.pull("beginner")
	var active: Dictionary = port.dispatch("reveal", 0, initial.value.revision)
	assert_true(active.ok)
	var flagged: Dictionary = port.dispatch("flag", 2, active.value.revision)
	assert_true(flagged.ok)
	var board_before: Dictionary = coordinator.get_state().value.board
	var economy_before: Dictionary = state_port.capture().value.backup
	var generation_before: Array = generation.call_log.duplicate(true)
	var suspended: Dictionary = port.set_foreground(false, flagged.value.revision)
	assert_true(suspended.ok)
	assert_true(suspended.value.custody)
	assert_eq(coordinator.get_state().value.phase, "ACTIVE_SUSPENDED")
	assert_eq(coordinator.get_state().value.board, board_before)
	_assert_public_grid_projection(suspended.value)
	for cell: Dictionary in suspended.value.cells: assert_eq(cell.actions, [])
	var counter_before: int = root_store.next_counter
	assert_false(port.dispatch("unflag", 2, suspended.value.revision).ok)
	assert_true(port.set_foreground(false, suspended.value.revision).ok)
	assert_eq(root_store.next_counter, counter_before, "Hidden idempotence and inert cells allocate nothing.")
	var resumed: Dictionary = port.set_foreground(true, suspended.value.revision)
	assert_true(resumed.ok)
	assert_false(resumed.value.custody)
	assert_eq(coordinator.get_state().value.phase, "ACTIVE_VISIBLE")
	assert_eq(coordinator.get_state().value.board, board_before)
	assert_eq(resumed.value.cells, flagged.value.cells)
	assert_eq(state_port.capture().value.backup, economy_before)
	assert_eq(generation.call_log, generation_before)
	counter_before = root_store.next_counter
	assert_true(port.set_foreground(true, resumed.value.revision).ok)
	assert_eq(root_store.next_counter, counter_before)


func test_foreground_noops_unpaid_and_cold_preparation_parks_exact_frontier() -> void:
	state_port.generation_capabilities = ["first_cell_safe", "forced_no_guess"]
	var unpaid: Dictionary = port.pull("beginner")
	var counter_before: int = root_store.next_counter
	assert_true(port.set_foreground(false, unpaid.value.revision).ok)
	assert_true(port.set_foreground(true, unpaid.value.revision).ok)
	assert_eq(root_store.next_counter, counter_before)
	var context: Dictionary = coordinator.get_entry_context("beginner").value
	var begin_tx := _issue_transaction()
	assert_true(coordinator.begin_debug_preparation({
		"transaction_id": begin_tx.id, "transaction_issuer_receipt": begin_tx.receipt,
		"expected_identity": context.identity, "expected_revision": context.revision, "difficulty_id": "beginner",
	}).ok)
	# A fresh presentation owner models cold Main mounting the already saved frontier.
	port = PORT.new()
	assert_true(port.configure(coordinator, issuer).ok)
	var preparing: Dictionary = port.pull("beginner")
	assert_true(preparing.ok, str(preparing))
	var frontier_before: Dictionary = coordinator.get_state().value
	var calls_before: Array = generation.call_log.duplicate(true)
	counter_before = root_store.next_counter
	assert_true(port.set_foreground(true, preparing.value.revision).ok)
	assert_true(port.can_park_preparation(preparing.value.revision))
	assert_true(port.set_foreground(false, preparing.value.revision).ok)
	assert_false(port.can_park_preparation(preparing.value.revision + 1))
	assert_false(port.set_foreground(false, preparing.value.revision + 1).ok)
	assert_eq(coordinator.get_state().value, frontier_before)
	assert_eq(generation.call_log, calls_before, "Show and Home never start or advance search.")
	assert_eq(root_store.next_counter, counter_before)
	var slices: Array[Dictionary] = [{"done": true, "layout": {"schema_version": 1, "width": 3, "height": 3,
		"mine_indices": [1], "mine_count": 1}, "forced_cell": 0, "proof_sha256": null}]
	generation.arm_search_slices(slices)
	var slice_tx := _issue_transaction()
	assert_true(coordinator.run_debug_preparation_slice({
		"transaction_id": slice_tx.id, "transaction_issuer_receipt": slice_tx.receipt,
		"expected_identity": context.identity, "expected_revision": preparing.value.revision,
	}).ok)
	var prepared: Dictionary = port.pull("beginner")
	var snapshot_before: Dictionary = coordinator.get_state().value
	counter_before = root_store.next_counter
	assert_true(port.set_foreground(false, prepared.value.revision).ok)
	assert_true(port.set_foreground(true, prepared.value.revision).ok)
	assert_eq(root_store.next_counter, counter_before)
	assert_eq(coordinator.get_state().value, snapshot_before)


func test_foreground_stale_revision_refuses_before_allocation_and_returns_current_public_view() -> void:
	var initial: Dictionary = port.pull("beginner")
	var active: Dictionary = port.dispatch("reveal", 0, initial.value.revision)
	var snapshot: Dictionary = coordinator.get_state().value
	var tx := _issue_transaction()
	assert_true(coordinator.set_flag({"transaction_id": tx.id, "transaction_issuer_receipt": tx.receipt,
		"expected_identity": snapshot.identity, "expected_revision": snapshot.revision, "cell_index": 2, "flagged": true}).ok)
	var counter_before: int = root_store.next_counter
	var refused: Dictionary = port.set_foreground(false, active.value.revision)
	assert_eq(refused.code, &"stale_minesweeper_presentation")
	assert_eq(refused.value.cells[2].mark, "flag")
	assert_eq(coordinator.get_state().value.phase, "ACTIVE_VISIBLE")
	assert_eq(root_store.next_counter, counter_before)
	assert_eq(port.set_foreground(false, initial.value.revision).code, &"stale_minesweeper_presentation")
	assert_eq(root_store.next_counter, counter_before)


func test_foreground_cannot_hide_or_resume_an_unsettled_terminal() -> void:
	var initial: Dictionary = port.pull("beginner")
	var active: Dictionary = port.dispatch("reveal", 0, initial.value.revision)
	var terminal: Dictionary = port.dispatch("reveal", 1, active.value.revision)
	assert_true(terminal.value.terminal)
	var snapshot_before: Dictionary = coordinator.get_state().value
	var counter_before: int = root_store.next_counter
	assert_eq(port.set_foreground(false, terminal.value.revision).code, &"minesweeper_action_not_available")
	assert_eq(port.set_foreground(true, terminal.value.revision).code, &"minesweeper_action_not_available")
	assert_eq(root_store.next_counter, counter_before)
	assert_eq(coordinator.get_state().value, snapshot_before)

func after_each() -> void:
	_input_fixture.restore_map()
	_input_fixture = null


func test_preparation_is_explicit_and_retry_reuses_exact_issued_request() -> void:
	var owner := PreparationOwner.new()
	var presentation := PORT.new()
	assert_true(presentation.configure(owner,issuer).ok)
	var counter: int = root_store.next_counter
	var initial: Dictionary = presentation.pull("beginner")
	assert_true(initial.ok,str(initial))
	assert_true(owner.preparation_calls.is_empty(),"Pure pull performs no preparation work.")
	assert_eq(root_store.next_counter,counter)
	var failed: Dictionary = presentation.advance_preparation(initial.value.revision)
	assert_false(failed.ok)
	assert_eq(owner.preparation_calls.size(),1)
	counter = root_store.next_counter
	owner.fail_preparation = false
	var retry: Dictionary = presentation.advance_preparation(initial.value.revision)
	assert_true(retry.ok,str(retry))
	assert_true(retry.advanced)
	assert_eq(owner.preparation_calls.size(),2)
	assert_eq(owner.preparation_calls[0],owner.preparation_calls[1])
	assert_eq(root_store.next_counter,counter)
	var idle: Dictionary = presentation.advance_preparation(initial.value.revision)
	assert_eq(idle,{"ok":true,"advanced":false})
	assert_eq(root_store.next_counter,counter)
	assert_eq(owner.preparation_calls.size(),2)


func test_preparation_rejects_stale_identity_or_revision_without_issuance() -> void:
	var owner := PreparationOwner.new()
	var presentation := PORT.new()
	assert_true(presentation.configure(owner,issuer).ok)
	var initial: Dictionary = presentation.pull("beginner")
	var counter: int = root_store.next_counter
	assert_false(presentation.advance_preparation(initial.value.revision+1).ok)
	owner.entry_identity.branch_id = "restored-other-branch"
	assert_false(presentation.advance_preparation(initial.value.revision).ok)
	assert_true(owner.preparation_calls.is_empty())
	assert_eq(root_store.next_counter,counter)


func test_preparation_parking_refuses_owner_recovery_without_allocation() -> void:
	state_port.generation_capabilities = ["first_cell_safe", "forced_no_guess"]
	var initial: Dictionary = port.pull("beginner")
	var started: Dictionary = port.advance_preparation(initial.value.revision)
	assert_true(started.ok, str(started))
	if not started.ok: return
	var before: Dictionary = coordinator.get_state().value
	var calls: Array = generation.call_log.duplicate(true)
	var counter: int = root_store.next_counter
	state_port.latch_fatal_for_test({"code": &"injected_recovery"})
	assert_false(port.can_park_preparation(started.value.revision))
	assert_false(port.set_foreground(false, started.value.revision).ok)
	assert_eq(coordinator._board_state.read_state(), before)
	assert_eq(generation.call_log, calls)
	assert_eq(root_store.next_counter, counter)


func test_first_reveal_and_routine_commands_all_issue_deferred() -> void:
	var first: Dictionary = port.pull("beginner")
	var after_reveal: Dictionary = port.dispatch("reveal", 0, first.value.revision)
	assert_true(after_reveal.ok, JSON.stringify(after_reveal))
	assert_eq(root_store.calls_to(&"issue_deferred").size(), 1,
		"first Reveal defers its receipt too: the pre-board checkpoint flushes the ledger before its own bytes")
	assert_eq(root_store.calls_to(&"issue").size(), 0, "no command rewrites the issuer root on its own")
	var after_flag: Dictionary = port.dispatch("flag", 2, after_reveal.value.revision)
	assert_true(after_flag.ok, JSON.stringify(after_flag))
	var after_unflag: Dictionary = port.dispatch("unflag", 2, after_flag.value.revision)
	assert_true(after_unflag.ok, JSON.stringify(after_unflag))
	assert_eq(root_store.calls_to(&"issue_deferred").size(), 3, "first Reveal, flag and unflag all defer")
	assert_eq(root_store.calls_to(&"issue").size(), 0, "no command takes the durable issue")
	assert_eq(after_unflag.value.revision, 3, "deferred receipts still verify through the real coordinator")


func test_pull_and_other_entries_settle_a_deferred_terminal_before_proceeding() -> void:
	var settlement_owner := TerminalSettlementOwner.new()
	settlement_owner.completion_calls.append({})
	var settlement_port := PORT.new()
	assert_true(settlement_port.configure(settlement_owner, issuer).get("ok", false))
	var active: Dictionary = settlement_port.pull("beginner")
	var terminal_command: Dictionary = settlement_port.dispatch("reveal", 1, active["value"]["revision"])
	assert_eq(terminal_command.get("code"), &"minesweeper_settlement_pending")
	assert_eq(settlement_owner.completion_calls.size(), 1, "the seeded call is the only one so far")
	var pulled: Dictionary = settlement_port.pull("beginner")
	assert_true(pulled.get("ok", false), JSON.stringify(pulled))
	assert_eq(settlement_owner.completion_calls.size(), 2, "pull settles the deferred terminal first")
	assert_false(settlement_port.has_pending_settlement())
	assert_true(settlement_port.settle_pending().get("ok", false), "settling with nothing pending is a no-op")
	assert_eq(settlement_owner.completion_calls.size(), 2)
