extends RefCounted

const QUERY := preload("res://scripts/application/minesweeper/MinesweeperBoardPresentationQuery.gd")
const OWNER := preload("res://scripts/application/run/DatingPhysicalOwner.gd")
const ATTEMPTS := preload("res://scripts/profile/DatingAttemptLedger.gd")
const READ_ONLY := preload("res://scripts/domain/ReadOnlyData.gd")
var _physical_owner: OWNER
var _commands: Dictionary = {}

func configure(owner: Object) -> Dictionary:
	if not owner is OWNER:
		return _fail(&"invalid_physical_owner", "Scene Challenge requires its physical owner", {})
	if _physical_owner != null and _physical_owner != owner:
		return _fail(&"presentation_port_already_configured", "physical owner is already configured", {})
	var replay := _physical_owner == owner
	_physical_owner = owner
	return _ok({"configured": true, "already_configured": replay, "owner_instance_id": owner.get_instance_id()})

func is_ready() -> bool:
	return _physical_owner != null

func begin(request: Dictionary) -> Dictionary:
	if not is_ready(): return _fail(&"dating_physical_owner_unconfigured", "", {})
	var keys: Array = request.keys()
	keys.sort()
	if keys != ["command_sha256", "completion_transaction_id", "context"] or not request.context is Dictionary \
			or request.context.get("kind") != "scene_challenge" or ATTEMPTS.semantic_slot(request.context).is_empty():
		return _fail(&"invalid_scene_challenge_command", "", {})
	var admitted := _physical_owner.begin_physical(request)
	if not admitted.ok: return admitted
	var command: Dictionary = admitted.value.command.merged({"physical_token": admitted.value.physical_token}, true)
	READ_ONLY.freeze(command)
	_commands[str(command.completion_transaction_id)] = command
	return _ok({"presentation_command": command})

func pull_physical(command: Dictionary) -> Dictionary:
	var trusted := _trusted_command(command)
	if not trusted.ok: return trusted
	return _physical_owner.pull_physical(str(command.physical_token))

func pull_scene_panel(command: Dictionary) -> Dictionary:
	var trusted := _trusted_command(command)
	if not trusted.ok: return trusted
	return _physical_owner.pull_scene_panel(str(command.physical_token))

func pull_scene_panel_view(command: Dictionary) -> Dictionary:
	var result := pull_scene_panel(command)
	if result.ok and result.value.board != null: QUERY.freeze_projection(result.value.board)
	return result

func dispatch_scene_panel_action(command: Dictionary, action: String, cell_index: int,
		expected_revision: int, include_board: bool = true) -> Dictionary:
	var trusted := _trusted_command(command)
	if not trusted.ok: return trusted
	return _physical_owner.dispatch_scene_panel_action(str(command.physical_token), action, cell_index, expected_revision, include_board)

func submit_scene_panel_action(command: Dictionary, action: String, cell_index: int, expected_revision: int) -> Dictionary:
	return dispatch_scene_panel_action(command, action, cell_index, expected_revision, false)

func close_scene_challenge(command: Dictionary) -> Dictionary:
	var trusted := _trusted_command(command)
	if not trusted.ok: return trusted
	return _physical_owner.close_scene_challenge(str(command.physical_token))

func _trusted_command(command: Dictionary) -> Dictionary:
	if not is_ready(): return _fail(&"dating_physical_owner_unconfigured", "", {})
	var completion_id := str(command.get("completion_transaction_id", ""))
	if completion_id.is_empty() or _commands.get(completion_id) != command:
		return _fail(&"presentation_command_conflict", "the command differs from the admitted command", {})
	return _ok(command)

static func _ok(value: Dictionary) -> Dictionary:
	return {"ok": true, "code": &"ok", "value": value, "receipt": {}}

static func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}
