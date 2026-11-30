class_name ArtManifest
extends RefCounted
const GALLERY_IDS := ["picture1", "picture2", "picture3", "picture4", "picture5"]
const PLACEMENTS_PATH := "res://data/manifests/art_placements.json"
const IMAGE_EXTENSIONS := ["png", "svg", "webp", "jpg", "jpeg"]
static var _placements: Dictionary = {}
static var _placements_loaded := false
static var _overlay_records: Dictionary = {}
static var _gallery_textures: Dictionary = {}

static func reload_placements(path: String = PLACEMENTS_PATH) -> bool:
	_placements = {}
	_placements_loaded = true
	_overlay_records.clear()
	_gallery_textures.clear()
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or parsed.get("schema_version") != 1:
		return false
	if not parsed.get("assets") is Dictionary or not parsed.get("scenes") is Dictionary:
		return false
	_placements = parsed
	var overlays: Variant = _placements.get("overlay_labels", {})
	if overlays is Dictionary:
		for preset: Variant in overlays.values():
			if preset is Dictionary and preset.get("rect") is Array:
				for index: int in preset.rect.size():
					var component: Variant = preset.rect[index]
					if component is float and is_finite(component) and component == floorf(component):
						preset.rect[index] = int(component)
				preset.rect.make_read_only()
	return true

static func _catalog() -> Dictionary:
	if not _placements_loaded:
		reload_placements()
	return _placements

static func _asset(asset_id: String) -> Dictionary:
	var catalog := _catalog()
	var value: Variant = _overlay_records.get(asset_id, catalog.get("assets", {}).get(asset_id, {}))
	return value if value is Dictionary else {}

static func _key(category: String, asset_id: String) -> String:
	return asset_id if category.is_empty() else category + "." + asset_id

static func get_asset_path(asset_id: String) -> String:
	return str(_asset(asset_id).get("path", ""))

static func get_path(category: String, asset_id: String) -> String:
	return get_asset_path(_key(category, asset_id))

static func get_texture(asset_id: String, expected_size: Vector2i = Vector2i.ZERO) -> Texture2D:
	var path := str(_asset(asset_id).get("path", ""))
	if not path.begins_with("res://") or not IMAGE_EXTENSIONS.has(path.get_extension().to_lower()):
		return null
	var texture: Texture2D = _gallery_textures.get(asset_id)
	if texture == null or texture.resource_path != path:
		if not ResourceLoader.exists(path, "Texture2D"): return null
		texture = load(path) as Texture2D
	if texture == null or (expected_size != Vector2i.ZERO and texture.get_size() != Vector2(expected_size)):
		return null
	if asset_id in GALLERY_IDS: _gallery_textures[asset_id] = texture
	return texture

static func uses_split_panels(entry_id: String) -> bool:
	var placement: Variant = _catalog().get("scenes", {}).get(entry_id, {})
	return placement is Dictionary and placement.get("split_panels", false) == true

static func get_scene_art(entry_id: String) -> Dictionary:
	var value: Variant = _catalog().get("scenes", {}).get(entry_id, {})
	if not value is Dictionary:
		return {"background": "", "portraits": [], "cg": ""}
	var portraits: Array[String] = []
	var raw: Variant = value.get("portraits", [])
	if raw is Array:
		for portrait: Variant in raw:
			if portrait is String and portraits.size() < 2:
				portraits.append(portrait)
	return {"background": str(value.get("background", "")), "portraits": portraits,
		"cg": str(value.get("cg", ""))}

static func _presentation_commands_view(entry_id: String) -> Dictionary:
	var entries: Variant = _catalog().get("presentation_entries", {})
	if entries is Dictionary:
		var commands: Variant = entries.get(entry_id, [])
		if commands is Array:
			var valid := true
			for command: Variant in commands:
				if not command is Dictionary or command.get("kind") not in ["checkpoint", "show", "remove"] \
						or not command.get("id") is String or command.id.is_empty():
					valid = false
					break
			if valid: return {"ok": true, "value": commands}
	return {"ok": false, "code": &"reading_content_error",
		"message": "Invalid presentation commands at entry: " + entry_id,
		"details": {"entry_id": entry_id}}

static func apply_entry_presentation(entry_id: String, previous: Dictionary) -> Dictionary:
	var commands := _presentation_commands_view(entry_id)
	if not commands.ok: return commands
	var state := previous
	var autosave := false
	for command: Dictionary in commands.value:
		match command.get("kind", ""):
			"checkpoint":
				state = {"checkpoint_id": command.id, "overlays": []}
				autosave = true
			"show", "remove":
				if state.is_empty():
					return {"ok": false, "code": &"presentation_checkpoint_required", "reference": entry_id}
				if state.has("background"):
					var inline_command := {"kind": "show", "id": command.id, "slot": command.id} if command.kind == "show" else {"kind": "hide", "slot": command.id}
					var applied := apply_presentation_commands([inline_command], state)
					if not applied.ok: return applied
					state = applied.value.state
				else:
					var show: bool = command.kind == "show"
					if state.overlays.has(command.id) == show: continue
					if is_same(state, previous):
						state = state.duplicate()
						state.overlays = state.overlays.duplicate()
					if show: state.overlays.append(command.id)
					else: state.overlays.erase(command.id)
			_:
				return {"ok": false, "code": &"presentation_command_invalid", "reference": entry_id}
	if not state.is_empty():
		var resolved := resolve_saved_presentation_view(state)
		if not resolved.ok: return resolved
	return {"ok": true, "value": {"state": state, "autosave": autosave}}

static func validate_presentation_commands(commands: Array) -> Dictionary:
	for command: Dictionary in commands:
		if command.kind == "scene":
			if not _catalog().get("scenes", {}).has(command.id):
				return _presentation_reference_error("scene preset", command.id)
			var scene := get_scene_art(command.id)
			for asset_id: String in [scene.background, scene.cg] + scene.portraits:
				if not asset_id.is_empty() and _asset(asset_id).is_empty():
					return _presentation_reference_error("scene asset", asset_id)
		if command.kind == "background" and _asset(command.id).is_empty():
			return _presentation_reference_error("background", command.id)
		if command.kind == "show":
			var preset: Dictionary = _catalog().get("overlay_labels", {}).get(command.id, {})
			if preset.is_empty() or _asset(str(preset.get("asset_id", ""))).is_empty() \
					or not preset.get("rect") is Array or preset.rect.size() != 4:
				return _presentation_reference_error("overlay", command.id)
			for component: Variant in preset.rect:
				if typeof(component) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(component)):
					return _presentation_reference_error("overlay rectangle", command.id)
			if preset.rect[2] <= 0 or preset.rect[3] <= 0:
				return _presentation_reference_error("overlay rectangle", command.id)
	return {"ok": true}

static func make_scene_presentation(entry_id: String) -> Dictionary:
	var state := get_scene_art(entry_id)
	state.merge({"checkpoint_id": "", "scene_entry_id": entry_id, "split_panels": uses_split_panels(entry_id),
		"audio_plan_id": "", "overlays": []})
	return state

static func entry_base_presentation(commands: Array) -> Dictionary:
	var preset_id := ""
	for command: Dictionary in commands:
		if command.kind == "scene": preset_id = command.id
	return make_scene_presentation(preset_id) if not preset_id.is_empty() else {}

static func apply_presentation_commands(commands: Array, previous: Dictionary) -> Dictionary:
	if commands.is_empty(): return {"ok": true, "value": {"state": previous, "autosave": false}}
	var state: Dictionary
	if previous.is_empty():
		state = {"checkpoint_id": "", "scene_entry_id": "", "background": "", "portraits": [],
			"cg": "", "split_panels": false, "audio_plan_id": "", "overlays": []}
	elif previous.has("background"):
		state = previous.duplicate()
		state.overlays = previous.overlays.duplicate()
	else:
		var resolved := resolve_saved_presentation_view(previous)
		if not resolved.ok: return resolved
		state = resolved.value
		for overlay: Dictionary in state.overlays:
			if not overlay.has("slot"): overlay["slot"] = overlay.label
	var autosave := false
	for command: Dictionary in commands:
		match command.kind:
			"scene":
				var preset := get_scene_art(command.id)
				state.merge(preset, true)
				state.scene_entry_id = command.id
				state.split_panels = uses_split_panels(command.id)
			"background": state.background = command.id
			"checkpoint":
				state.checkpoint_id = command.id
				autosave = true
			"show":
				var preset: Dictionary = _catalog().get("overlay_labels", {}).get(command.id, {})
				if preset.is_empty(): return _presentation_reference_error("overlay", command.id)
				var overlay := {"slot": command.slot, "label": command.id,
					"asset_id": preset.asset_id, "rect": preset.rect}
				var position := -1
				for index: int in state.overlays.size():
					if state.overlays[index].slot == command.slot: position = index
				if position < 0: state.overlays.append(overlay)
				else: state.overlays[position] = overlay
			"hide":
				for index: int in range(state.overlays.size() - 1, -1, -1):
					if state.overlays[index].slot == command.slot: state.overlays.remove_at(index)
	return {"ok": true, "value": {"state": state, "autosave": autosave}}

static func resolve_saved_presentation_view(state: Dictionary) -> Dictionary:
	if state.is_empty(): return {"ok": true, "value": {}}
	if not state.has("background"):
		if state.size() != 2 or not state.get("checkpoint_id") is String or not state.get("overlays") is Array:
			return _presentation_reference_error("saved presentation", "shape")
		return resolve_presentation(state.checkpoint_id, state.overlays)
	if state.size() != 8 or not state.get("checkpoint_id") is String or not state.get("scene_entry_id") is String \
			or not state.get("background") is String or not state.get("portraits") is Array \
			or not state.get("cg") is String or not state.get("split_panels") is bool \
			or not state.get("audio_plan_id") is String or not state.get("overlays") is Array:
		return _presentation_reference_error("saved presentation", "shape")
	var slots := {}
	for overlay: Variant in state.overlays:
		if not overlay is Dictionary or overlay.size() != 4 or not overlay.get("slot") is String \
				or not overlay.get("label") is String or not overlay.get("asset_id") is String \
				or not overlay.get("rect") is Array or overlay.rect.size() != 4 or slots.has(overlay.slot):
			return _presentation_reference_error("saved overlay", "shape")
		for component: Variant in overlay.rect:
			if typeof(component) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(component)):
				return _presentation_reference_error("saved overlay", "rectangle")
		if overlay.rect[2] <= 0 or overlay.rect[3] <= 0:
			return _presentation_reference_error("saved overlay", "rectangle")
		slots[overlay.slot] = true
	for portrait: Variant in state.portraits:
		if not portrait is String: return _presentation_reference_error("saved portrait", "shape")
	return {"ok": true, "value": state}

static func resolve_presentation(checkpoint_id: String, overlay_labels: Array) -> Dictionary:
	var catalog := _catalog()
	var checkpoints: Variant = catalog.get("presentation_checkpoints", {})
	if not checkpoints is Dictionary: return _presentation_reference_error("checkpoint", checkpoint_id)
	var checkpoint: Variant = checkpoints.get(checkpoint_id)
	if not checkpoint is Dictionary or not checkpoint.get("scene_entry_id") is String \
			or not checkpoint.get("audio_plan_id") is String:
		return _presentation_reference_error("checkpoint", checkpoint_id)
	var entry_id: String = checkpoint.scene_entry_id
	if not catalog.scenes.has(entry_id):
		return _presentation_reference_error("scene", entry_id)
	var overlays: Array = []
	var seen := {}
	for label: Variant in overlay_labels:
		if not label is String or seen.has(label):
			return {"ok": false, "code": &"presentation_overlay_invalid", "reference": str(label)}
		var labels: Variant = catalog.get("overlay_labels", {})
		if not labels is Dictionary: return _presentation_reference_error("overlay", label)
		var overlay: Variant = labels.get(label)
		if not overlay is Dictionary or not overlay.get("asset_id") is String \
				or not overlay.get("rect") is Array or overlay.rect.size() != 4:
			return _presentation_reference_error("overlay", label)
		for component: Variant in overlay.rect:
			if typeof(component) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(component)):
				return {"ok": false, "code": &"presentation_overlay_invalid", "reference": label}
		if overlay.rect[2] <= 0 or overlay.rect[3] <= 0:
			return {"ok": false, "code": &"presentation_overlay_invalid", "reference": label}
		seen[label] = true
		overlays.append({"label": label, "asset_id": overlay.asset_id, "rect": overlay.rect})
	var presentation := get_scene_art(entry_id)
	presentation.merge({"checkpoint_id": checkpoint_id, "scene_entry_id": entry_id,
		"split_panels": uses_split_panels(entry_id), "audio_plan_id": checkpoint.audio_plan_id,
		"overlays": overlays})
	return {"ok": true, "value": presentation}

static func _presentation_reference_error(kind: String, reference: String) -> Dictionary:
	return {"ok": false, "code": &"reading_content_error", "reference": reference,
		"message": "Required presentation %s is missing: %s" % [kind, reference],
		"details": {"reference_kind": kind, "reference_id": reference}}

static func get_expected_art_paths() -> Dictionary:
	var result: Dictionary = {}
	var assets: Dictionary = _catalog().get("assets", {}).merged(_overlay_records, true)
	for asset_id: String in assets:
		result[asset_id] = str(_asset(asset_id).get("path", ""))
	return result

static func get_expected_size(path: String) -> Vector2i:
	for asset_id: String in get_expected_art_paths():
		var record := _asset(asset_id)
		if str(record.get("path", "")) != path:
			continue
		var dimensions: Variant = record.get("size", [])
		if dimensions is Array and dimensions.size() == 2:
			return Vector2i(int(dimensions[0]), int(dimensions[1]))
	return Vector2i.ZERO

static func get_daily_main_scene_paths(day: int) -> Dictionary:
	var result: Dictionary = {}
	var scenes: Dictionary = _catalog().get("scenes", {})
	for entry_id: String in scenes:
		var record: Variant = scenes[entry_id]
		if record is Dictionary and record.get("day") == day:
			result[entry_id] = get_asset_path(str(record.get("background", "")))
	return result

static func get_missing_art_report() -> Dictionary:
	var result: Dictionary = {}
	for asset_id: String in get_expected_art_paths():
		if get_texture(asset_id) == null:
			result[asset_id] = get_asset_path(asset_id)
	return result

static func set_overlay_info(category: String, asset_id: String, path: String,
		expected_size: Vector2i, status: String) -> void:
	_catalog()
	_gallery_textures.erase(_key(category, asset_id))
	_overlay_records[_key(category, asset_id)] = {"path": path,
		"size": [expected_size.x, expected_size.y], "status": status}
