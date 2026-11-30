extends "res://scripts/domain/run/RunLifecycle.gd"

var records: Dictionary = {}


func to_dict() -> Dictionary:
	return super.to_dict().merged(records.duplicate(true), true)


func prepare_restore(candidate: Dictionary) -> Dictionary:
	return {"ok": true, "value": {"candidate": candidate}}


func commit_restore(candidate: Dictionary) -> Dictionary:
	records = candidate.duplicate(true)
	_day = clampi(int(records.day), 1, 7)
	return {"ok": true}
