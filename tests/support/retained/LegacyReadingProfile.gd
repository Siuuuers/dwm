extends "res://autoload/ProfileManager.gd"
## The retained reader fixtures can present a registered legacy line without a caption variant.

var _line_ids := {}

func configure_line_registry(registry: Dictionary) -> Dictionary:
	for line: Dictionary in registry.get("reply_lines", registry.get("lines", [])):
		_line_ids[line.line_id] = true
	for atom: Dictionary in registry.get("atoms", []):
		if atom.kind == "observer_presentation": _line_ids[atom.associated_line_id] = true
	return {"ok": true}

func mark_line_visited(line_id: String) -> Dictionary:
	if not _line_ids.has(line_id): return _failure(&"unregistered_line_id", line_id)
	if is_line_visited(line_id): return {"ok": true, "unchanged": true}
	return commit_prepared_profile(_profile.merged({"visited_line_ids": _profile.visited_line_ids + [line_id]}, true))
