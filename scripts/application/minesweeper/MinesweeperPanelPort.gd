class_name MinesweeperPanelPort
extends RefCounted

const READ_ONLY := preload("res://scripts/domain/ReadOnlyData.gd")
const BOARD_PORT := preload("res://scripts/application/minesweeper/MinesweeperPresentationPort.gd")
const REGISTER := preload("res://scripts/application/minesweeper/MinesweeperRegisterQuery.gd")
const ASSIGNMENTS := preload("res://scripts/application/minesweeper/MinesweeperAssignmentsQuery.gd")
const PLAY_ACTIONS: Array[String] = ["reveal", "flag", "drag", "assignments", "rules"]
const PLAY_ACTIONS_WITH_NEW_BOARD: Array[String] = ["reveal", "flag", "drag", "assignments", "rules", "new_board"]
const SETTLED_ACTIONS: Array[String] = ["new_board", "assignments", "rules"]

var _owner: Object = null
var _issuer: Object = null
var _game_state: Object = null
var _catalog: Object = null
var _board_port: Object = null
var _presented_revision := -1
var _presented_register: Dictionary = {}
var _presented_session: Dictionary = {}
var _held_terminal: Dictionary = {}
var _held_session: Dictionary = {}


func configure(owner: Object, issuer: Object, game_state: Object, catalog: Object) -> Dictionary:
	if _board_port != null:
		if _owner == owner and _issuer == issuer and _game_state == game_state and _catalog == catalog:
			return {"ok": true, "value": {"already_configured": true}}
		return {"ok": false, "code": &"minesweeper_panel_already_configured"}
	if not is_instance_valid(owner) or not is_instance_valid(issuer) \
			or not is_instance_valid(game_state) or not game_state.has_method("capture_live_session") \
			or not is_instance_valid(catalog) or not catalog.has_method("get_minesweeper_tasks"):
		return _unavailable()
	var candidate := BOARD_PORT.new()
	if not candidate.configure(owner, issuer).get("ok", false): return _unavailable()
	_owner = owner
	_issuer = issuer
	_game_state = game_state
	_catalog = catalog
	_board_port = candidate
	for signal_name: StringName in [&"day_changed", &"daily_state_reset"]:
		if game_state.has_signal(signal_name) \
				and not game_state.is_connected(signal_name, _on_game_state_day_changed):
			game_state.connect(signal_name, _on_game_state_day_changed)
	return {"ok": true, "value": {"already_configured": false}}


func pull() -> Dictionary:
	_presented_revision = -1
	_presented_register = {}
	if _board_port == null or not is_instance_valid(_owner) \
			or not is_instance_valid(_issuer) or not is_instance_valid(_game_state) \
			or not is_instance_valid(_catalog):
		return _unavailable()
	_discard_stale_terminal()
	if not _held_terminal.is_empty():
		if not _owner.has_method("get_configuration_context"):
			return _present_success(_held_terminal)
		_clear_held_terminal()
	var initial: Variant = _owner.call(&"read_state")
	if not initial is Dictionary or not initial.get("ok", false) \
			or not initial.get("value") is Dictionary:
		return _unavailable()
	var snapshot: Dictionary = initial.value
	var register: Dictionary = REGISTER.desktop(snapshot, _game_state)
	if not register.get("ok", false): return _unavailable()
	var board: Dictionary = _board_port.call(&"pull", register.value.difficulty)
	var assignments: Dictionary = ASSIGNMENTS.from_sources(_game_state, _catalog)
	if not assignments.get("ok", false): return _unavailable()
	if board.get("value") is Dictionary and bool(board.value.get("terminal", false)):
		var terminal := _terminal_view(board.value, register.value, assignments.value,
			board.get("ok", false))
		if terminal.is_empty(): return _unavailable()
		if board.get("ok", false):
			return _hold_terminal(terminal)
		return {"ok": false, "code": &"minesweeper_panel_command_refused",
			"value": _record_view(terminal, _session_marker())}
	if not board.get("ok", false): return _unavailable()
	if board.value.revision != snapshot.revision or board.value.custody != register.value.custody \
			or board.value.mine_estimate != register.value.mine_estimate:
		return _unavailable()
	var final_state: Variant = _owner.call(&"read_state")
	if not final_state is Dictionary or not final_state.get("ok", false) \
			or final_state.get("value") != snapshot:
		return _unavailable()
	var configuration: Dictionary = _board_port.get_configuration(board.value)
	if not configuration.get("ok", false): return _unavailable()
	var actions: Array[String] = []
	if not register.value.custody:
		actions = PLAY_ACTIONS_WITH_NEW_BOARD if configuration.value.new_board_enabled else PLAY_ACTIONS
		register.value.difficulty_enabled = configuration.value.difficulty_enabled
	return _present_success({
		"board": board.value, "register": register.value,
		"assignments": assignments.value, "actions": actions, "settled": false,
	})


var bench_board:=[0,0]

func dispatch(action: String, index: int, revision: int) -> Dictionary:
	var bench_start:=Time.get_ticks_usec()
	_discard_stale_terminal()
	if not _held_terminal.is_empty():
		if action != "new_board" or revision != int(_held_terminal.board.revision):
			return {"ok": false, "code": &"minesweeper_panel_command_refused",
				"value": _held_terminal}
		if _owner.has_method("get_configuration_context"):
			if not _has_fresh_difficulty(): return _refused()
			var dismissed: Dictionary = _board_port.replace_board(revision)
			if not dismissed.get("ok", false): return _refused()
		_clear_held_terminal()
		return pull()
	if not _has_fresh_difficulty(action in ["reveal", "flag", "unflag", "chord"]): return _refused()
	bench_board[0]=Time.get_ticks_usec()-bench_start
	var result: Dictionary
	if action == "new_board":
		result = _board_port.replace_board(revision)
	else:
		result = _board_port.call(&"dispatch", action, index, revision)
	bench_board[1]=Time.get_ticks_usec()-bench_start-bench_board[0]
	if result.get("value") is Dictionary and bool(result.value.get("terminal", false)):
		var assignments: Dictionary = ASSIGNMENTS.from_sources(_game_state, _catalog)
		if not assignments.get("ok", false) or _presented_register.is_empty(): return _unavailable()
		var settled_now: bool = result.get("ok", false) and result.get("code") != &"minesweeper_settlement_pending"
		var terminal := _terminal_view(result.value, _presented_register,
			assignments.value, settled_now)
		if terminal.is_empty(): return _unavailable()
		if result.get("ok", false):
			return _hold_terminal(terminal)
		return {"ok": false, "code": &"minesweeper_panel_command_refused",
			"value": _record_view(terminal, _session_marker())}
	if not result.get("ok", false): return _refused()
	if not _presented_register.get("foresight") is int:
		return pull()
	var routine_inputs := _routine_inputs()
	if routine_inputs.is_empty(): return pull()
	var routine_context: Dictionary = _board_port.get_accepted_routine_context(result.value)
	if routine_context.get("ok", false):
		var routine_view := _routine_view(result.value, routine_context.value, routine_inputs, revision)
		if not routine_view.is_empty(): return _present_success(routine_view)
	return pull()


func advance_preparation(expected_revision: int) -> Dictionary:
	_discard_stale_terminal()
	if not _held_terminal.is_empty():
		if has_pending_settlement():
			var unsettled: Dictionary = _held_terminal
			var settled: Dictionary = _board_port.settle_pending()
			var assignments: Dictionary = ASSIGNMENTS.from_sources(_game_state, _catalog)
			if not assignments.get("ok", false): return _unavailable()
			if not settled.get("ok", false) or not settled.get("value") is Dictionary:
				_clear_held_terminal()
				return {"ok": false, "code": &"minesweeper_panel_command_refused",
					"value": _record_view(unsettled, _session_marker())}
			var terminal := _terminal_view(settled.value, unsettled.register, assignments.value, true)
			if terminal.is_empty(): return _unavailable()
			var published := _hold_terminal(terminal)
			if published.get("ok", false): published["advanced"] = true
			return published
		return {"ok": true, "advanced": false}
	if _presented_revision < 0 or _presented_session.is_empty() or _session_marker() != _presented_session:
		return _refused()
	var result: Dictionary = _board_port.advance_preparation(expected_revision)
	if not result.get("ok", false): return _refused()
	if not result.get("advanced", false): return {"ok": true, "advanced": false}
	var refreshed := pull()
	if refreshed.get("ok", false): refreshed["advanced"] = true
	return refreshed


func has_pending_settlement() -> bool:
	return not _held_terminal.is_empty() and not bool(_held_terminal.get("settled", true)) \
			and _board_port != null and _board_port.has_method("has_pending_settlement") \
			and _board_port.has_pending_settlement()


func select_difficulty(difficulty: String, expected_revision: int) -> Dictionary:
	_discard_stale_terminal()
	if not _held_terminal.is_empty() and (expected_revision != int(_held_terminal.board.revision) \
			or difficulty not in _held_terminal.register.difficulty_enabled): return _refused_without_refresh()
	if not _has_fresh_difficulty(): return _refused()
	var result: Dictionary = _board_port.select_difficulty(difficulty, expected_revision)
	if not result.get("ok", false): return _refused()
	_clear_held_terminal()
	return pull()


func can_park_preparation(expected_revision: int) -> bool:
	if _board_port == null or not _held_terminal.is_empty() or _presented_revision < 0 \
			or _presented_session.is_empty() or _session_marker() != _presented_session:
		return false
	return _board_port.can_park_preparation(expected_revision)


func set_foreground(foreground: bool, expected_revision: int) -> Dictionary:
	_discard_stale_terminal()
	if not _held_terminal.is_empty():
		if expected_revision != int(_held_terminal.board.revision):
			return {"ok": false, "code": &"minesweeper_panel_command_refused",
				"value": _held_terminal}
		if _owner.has_method("get_configuration_context"):
			var retained: Dictionary = _board_port.set_foreground(foreground, expected_revision)
			if not retained.get("ok", false): return _refused()
			return pull()
		return _present_success(_held_terminal)
	if not _has_fresh_difficulty(): return _refused()
	var result: Dictionary = _board_port.call(&"set_foreground", foreground, expected_revision)
	if not result.get("ok", false): return _refused()
	return pull()


func _terminal_view(board: Dictionary, prior_register: Dictionary, assignments: Array,
		settled: bool) -> Dictionary:
	if not bool(board.get("terminal", false)) or not bool(board.get("custody", false)):
		return {}
	var final_metric: Dictionary = _board_port.get_terminal_foresight(board)
	if not final_metric.get("ok", false): return {}
	var rounds: Variant = _game_state.get("minesweeper_rounds_left")
	if typeof(rounds) != TYPE_INT: return {}
	var enabled: Array = []
	if settled:
		var configuration: Dictionary = _board_port.get_configuration(board)
		if not configuration.get("ok",false): return {}
		enabled = configuration.value.difficulty_enabled
	return {
		"board": board, "register": {
			"difficulty": prior_register.difficulty, "no_flag": prior_register.no_flag,
			"rounds": rounds, "mine_estimate": board.get("mine_estimate"), "foresight": final_metric.value,
			"custody": true, "difficulty_enabled": enabled,
		},
		"assignments": assignments,
		"actions": SETTLED_ACTIONS if settled else [],
		"settled": settled,
	}


func _routine_inputs() -> Dictionary:
	var assignments: Dictionary = ASSIGNMENTS.from_sources(_game_state, _catalog)
	if not assignments.get("ok", false): return {}
	var rounds: Variant = _game_state.get("minesweeper_rounds_left")
	if not rounds is int: return {}
	return {"assignments": assignments.value, "rounds": rounds}


func _routine_view(board: Dictionary, context: Dictionary, inputs: Dictionary,
		expected_revision: int) -> Dictionary:
	if _presented_register.is_empty() or bool(board.get("terminal", false)) \
			or bool(board.get("custody", true)) or context.size() != 4 or inputs.size() != 2:
		return {}
	if _presented_revision != expected_revision \
			or int(board.get("revision", -1)) != expected_revision + 1:
		return {}
	for key: String in ["difficulty", "foresight", "no_flag", "configuration"]:
		if not context.has(key): return {}
	if not context.difficulty is String or context.difficulty != _presented_register.difficulty \
			or not context.foresight is int or context.no_flag not in ["intact", "lost"] \
			or not context.configuration is Dictionary:
		return {}
	var configuration: Dictionary = context.configuration
	if configuration.size() != 2 or not configuration.get("difficulty_enabled") is Array \
			or not configuration.get("new_board_enabled") is bool:
		return {}
	if not inputs.get("assignments") is Array or not inputs.get("rounds") is int: return {}
	var register := {
		"difficulty": context.difficulty, "rounds": inputs.rounds,
		"mine_estimate": board.get("mine_estimate"), "foresight": context.foresight,
		"no_flag": context.no_flag, "custody": false,
		"difficulty_enabled": configuration.difficulty_enabled,
	}
	var actions := PLAY_ACTIONS_WITH_NEW_BOARD if configuration.new_board_enabled else PLAY_ACTIONS
	return {
		"board": board, "register": register,
		"assignments": inputs.assignments, "actions": actions, "settled": false,
	}


func _hold_terminal(value: Dictionary) -> Dictionary:
	var marker := _session_marker()
	if marker.is_empty(): return _unavailable()
	_held_terminal = value
	_held_session = marker
	return {"ok": true, "value": _record_view(value, marker)}


func _present_success(value: Dictionary) -> Dictionary:
	return {"ok": true, "value": _record_view(value, _session_marker())}


func _record_view(value: Dictionary, marker: Dictionary) -> Dictionary:
	_presented_revision = value.board.revision
	_presented_register = value.register
	_presented_session = marker
	READ_ONLY.freeze(value)
	return value


func _session_marker() -> Dictionary:
	if not is_instance_valid(_game_state): return {}
	var day: Variant = _game_state.get("day")
	var session: Variant = _game_state.call(&"capture_live_session")
	if typeof(day) != TYPE_INT or typeof(session) != TYPE_DICTIONARY \
			or not (session as Dictionary).get("ok", false) \
			or typeof((session as Dictionary).get("value")) != TYPE_DICTIONARY:
		return {}
	return {"day": int(day), "session": session["value"]}


func _discard_stale_terminal() -> void:
	if not _held_terminal.is_empty() and _session_marker() != _held_session:
		_clear_held_terminal()


func _clear_held_terminal() -> void:
	_held_terminal = {}
	_held_session = {}


func _on_game_state_day_changed(_day: int = -1) -> void:
	_clear_held_terminal()
	_presented_revision = -1
	_presented_register = {}


func _has_fresh_difficulty(active_cell_command: bool = false) -> bool:
	if _presented_revision < 0 or not is_instance_valid(_owner) or not is_instance_valid(_issuer) \
			or _presented_session.is_empty() or _session_marker() != _presented_session:
		return false
	if active_cell_command and _board_port.has_current_active_board(_presented_register.difficulty): return true
	var current: Variant = _owner.call(&"read_state")
	if not current is Dictionary or not current.get("ok", false) \
			or not current.get("value") is Dictionary:
		return false
	var difficulty: Variant = REGISTER.difficulty_of(current.value, _game_state)
	return difficulty is String and difficulty == _presented_register.difficulty


func _refused() -> Dictionary:
	var refreshed := pull()
	var result := {"ok": false, "code": &"minesweeper_panel_command_refused"}
	if refreshed.get("ok", false): result["value"] = refreshed.value
	elif refreshed.get("value") is Dictionary: result["value"] = refreshed.value
	return result


func _refused_without_refresh() -> Dictionary:
	var result := {"ok": false, "code": &"minesweeper_panel_command_refused"}
	if not _presented_register.is_empty(): result["value"] = _held_terminal
	return result


func _unavailable() -> Dictionary:
	return {"ok": false, "code": &"minesweeper_panel_unavailable"}
