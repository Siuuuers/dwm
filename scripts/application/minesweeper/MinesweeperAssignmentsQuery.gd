class_name MinesweeperAssignmentsQuery
extends RefCounted

const _FIXED_CATALOG := preload("res://scripts/data/DataCatalog.gd")
const _EXPECTED_IDS := _FIXED_CATALOG.MINESWEEPER_TASK_IDS


static func from_sources(game_state: Object, catalog: Object) -> Dictionary:
	if not is_instance_valid(game_state) or not is_instance_valid(catalog) \
			or not catalog.has_method("get_minesweeper_tasks"):
		return _unavailable()
	var claims: Variant = game_state.get("minesweeper_task_rewards_claimed")
	if not claims is Dictionary:
		return _unavailable()
	if catalog.get_script() != _FIXED_CATALOG and not _matches_catalog(catalog.call(&"get_minesweeper_tasks")):
		return _unavailable()
	var statuses: Array[bool] = []
	for task_id: String in _EXPECTED_IDS:
		statuses.append(claims.has(task_id))
	return {"ok": true, "value": statuses}


static func _matches_catalog(tasks: Variant) -> bool:
	if not tasks is Array or tasks.size() != _EXPECTED_IDS.size():
		return false
	for index: int in _EXPECTED_IDS.size():
		var task: Variant = tasks[index]
		if not task is Object or not is_instance_valid(task):
			return false
		var task_id: Variant = task.get("id")
		if not task_id is String or task_id != _EXPECTED_IDS[index]:
			return false
	return true


static func _unavailable() -> Dictionary:
	return {"ok": false, "code": &"minesweeper_assignments_unavailable"}
