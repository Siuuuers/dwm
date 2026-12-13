extends "res://scripts/application/backup/BackupPresentationPort.gd"
var _pause: Object

func configure_pause(saves: Object, pause: Object) -> Dictionary:
	if _pause != null and _pause != pause: return {"ok": false, "code": &"pause_backup_already_configured"}
	_pause = pause
	return configure(saves, "in_run", Callable(pause, "_backup_admission"))

func get_projection() -> Dictionary:
	var result := super.get_projection()
	if result.ok:
		_apply_pause_permissions(result.value.records)
	return result

func _project_prepared_record(source: Dictionary, action: String, admitted: bool) -> Dictionary:
	var record := super._project_prepared_record(source, action, admitted)
	_apply_pause_permissions([record])
	return record

func _apply_pause_permissions(records: Array) -> void:
	if records.any(func(record: Dictionary) -> bool: return record.actions.save) and not _pause.can_save_backup():
		for record: Dictionary in records:
			record.actions.save = false
	if records.any(func(record: Dictionary) -> bool: return record.actions.load) and not _pause.can_load_backup():
		for record: Dictionary in records:
			record.actions.load = false

func _quick_available(action: String) -> bool:
	if action == "save" and not _pause.can_save_backup(): return false
	if action == "load" and not _pause.can_load_backup(): return false
	return super._quick_available(action)


func commit_action(token: String) -> Dictionary:
	if _pending.has(token) and _pending[token].get("action") == "save":
		var prepared: Dictionary = _pause.prepare_backup_save()
		if not prepared.get("ok", false):
			cancel_action(token)
			return prepared
	if not _pending.has(token) or _pending[token].get("action") != "load":
		return super.commit_action(token)
	var released: Dictionary = await _pause.release_for_backup_load()
	if not released.get("ok", false):
		cancel_action(token)
		return released
	var result: Dictionary = super.commit_action(token)
	return await _pause.finish_backup_load(result)
