class_name ArtManifest
extends RefCounted
const _EMPTY := {}
const GALLERY_IDS := ["picture1", "picture2", "picture3", "picture4", "picture5"]
const PLACEMENTS_PATH := "res://data/manifests/art_placements.json"
const PACKED_PATH := "res://data/manifests/art_placements.bin"
const IMAGE_EXTENSIONS := ["png", "svg", "webp", "jpg", "jpeg"]
static var _assets: Dictionary = {}
static var _scenes: Dictionary = {}
static var _placements_loaded := false
static var _dimensions_by_path: Dictionary = {}
static var _gallery_textures: Dictionary = {}
static var _gallery_ids_by_path: Dictionary[String, Array] = {}
static var _missing_paths: Dictionary = {}
static var _placements: Dictionary = {}:
	set(value):
		_placements = value
		_assets = value.get("assets", {})
		_scenes = value.get("scenes", {})
		_clear_path_indexes()
		_gallery_textures.clear()

static func reload_placements(path: String = PLACEMENTS_PATH) -> bool:
	_placements = {}
	_placements_loaded = true
	var parsed: Variant
	if FileAccess.file_exists(path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	elif path == PLACEMENTS_PATH and FileAccess.file_exists(PACKED_PATH):
		parsed = preload("res://scripts/data/PackedCatalog.gd").read(PACKED_PATH)
	if not parsed is Dictionary: return false
	if parsed.get("schema_version") != 1 or not parsed.get("assets") is Dictionary or not parsed.get("scenes") is Dictionary:
		return false
	_placements = parsed
	var overlays: Variant = _placements.get("overlay_labels")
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
	if not _placements_loaded: reload_placements()
	var value: Variant = _assets.get(asset_id)
	return value if value is Dictionary else _EMPTY

static func _key(category: String, asset_id: String) -> String:
	return asset_id if category.is_empty() else category + "." + asset_id

static func get_asset_path(asset_id: String) -> String:
	return str(_asset(asset_id).get("path", ""))

static func get_path(category: String, asset_id: String) -> String:
	return get_asset_path(_key(category, asset_id))

static func _clear_path_indexes() -> void:
	_dimensions_by_path.clear()
	_missing_paths.clear()
	_gallery_ids_by_path.clear()

static func gallery_ids_for_path(path: String) -> Array:
	const NONE := []
	if _gallery_ids_by_path.is_empty():
		for id: String in GALLERY_IDS:
			_gallery_ids_by_path.get_or_add(get_asset_path(id), []).append(id)
		for ids: Array in _gallery_ids_by_path.values():
			ids.make_read_only()
	return _gallery_ids_by_path.get(path, NONE)

static func get_texture(asset_id: String, expected_size: Vector2i = Vector2i.ZERO) -> Texture2D:
	var texture: Texture2D = _gallery_textures.get(asset_id)
	var retained := texture != null
	if not retained:
		var path := get_asset_path(asset_id)
		if not path.begins_with("res://") or not IMAGE_EXTENSIONS.has(path.get_extension().to_lower()):
			return null
		texture = ResourceLoader.get_cached_ref(path) as Texture2D
		if texture == null:
			if _missing_paths.has(path): return null
			if ResourceLoader.exists(path, "Texture2D"):
				texture = load(path) as Texture2D
			elif path.begins_with("res://art/environments/paintings/") and path.ends_with(".jpg") and FileAccess.file_exists(path):
				var image := Image.new()
				if image.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path)) != OK: return null
				texture = ImageTexture.create_from_image(image)
				if texture != null: texture.resource_path = path
			else:
				_missing_paths[path] = true
				return null
			if texture == null: return null
	if expected_size != Vector2i.ZERO and texture.get_size() != Vector2(expected_size):
		return null
	if not retained and asset_id in GALLERY_IDS: _gallery_textures[asset_id] = texture
	return texture

static func _scene(entry_id: String) -> Variant:
	if not _placements_loaded: reload_placements()
	return _scenes.get(entry_id, _EMPTY)

static func _split(value: Variant) -> bool:
	return value is Dictionary and value.get("split_panels", false) == true

static func uses_split_panels(entry_id: String) -> bool:
	return _split(_scene(entry_id))

static func get_scene_art(entry_id: String) -> Dictionary:
	return _art(_scene(entry_id))

static func _art(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {"background": "", "portraits": [], "cg": ""}
	return {"background": str(value.get("background", "")), "portraits": _append_portraits(value, []),
		"cg": str(value.get("cg", ""))}

static func _append_portraits(value: Dictionary, portraits: Array[String]) -> Array[String]:
	var limit := portraits.size() + 2
	var raw: Variant = value.get("portraits")
	if raw is Array:
		for portrait: Variant in raw:
			if portrait is String:
				portraits.append(portrait)
				if portraits.size() == limit: break
	return portraits

static func _valid_rect_values(rect: Array) -> bool:
	for component: Variant in rect:
		if component is int: continue
		if not component is float or not is_finite(component): return false
	return rect[2] > 0 and rect[3] > 0

static func validate_presentation_commands(commands: Array) -> Dictionary:
	for command: Dictionary in commands:
		if command.kind == "scene":
			if not _placements_loaded: reload_placements()
			if not _scenes.has(command.id):
				return _presentation_reference_error("scene preset", command.id)
			var scene: Variant = _scenes[command.id]
			if not scene is Dictionary: continue
			var refs: Array[String] = [str(scene.get("background", "")), str(scene.get("cg", ""))]
			for asset_id: String in _append_portraits(scene, refs):
				if asset_id.is_empty(): continue
				var record: Variant = _assets.get(asset_id)
				if not record is Dictionary or record.is_empty():
					return _presentation_reference_error("scene asset", asset_id)
		if command.kind == "background" and _asset(command.id).is_empty():
			return _presentation_reference_error("background", command.id)
		if command.kind == "show":
			var preset: Dictionary = _catalog().get("overlay_labels", _EMPTY).get(command.id, _EMPTY)
			if preset.is_empty() or _asset(str(preset.get("asset_id", ""))).is_empty() \
					or not preset.get("rect") is Array or preset.rect.size() != 4:
				return _presentation_reference_error("overlay", command.id)
			if not _valid_rect_values(preset.rect):
				return _presentation_reference_error("overlay rectangle", command.id)
	return {"ok": true}

static func make_scene_presentation(entry_id: String) -> Dictionary:
	return _presentation(entry_id, "", "", [])

static func _presentation(entry_id: String, checkpoint_id: String, audio_plan_id: String, overlays: Array) -> Dictionary:
	var scene: Variant = _scene(entry_id)
	var state := _art(scene)
	state["checkpoint_id"] = checkpoint_id
	state["scene_entry_id"] = entry_id
	state["split_panels"] = _split(scene)
	state["audio_plan_id"] = audio_plan_id
	state["overlays"] = overlays
	return state

static func entry_base_presentation(commands: Array) -> Dictionary:
	var preset_id := ""
	for command: Dictionary in commands:
		if command.kind == "scene": preset_id = command.id
	return make_scene_presentation(preset_id) if not preset_id.is_empty() else {}

static func apply_presentation_commands(commands: Array, previous: Dictionary, entry_id: String = "") -> Dictionary:
	if commands.is_empty(): return {"ok": true, "value": {"state": previous, "autosave": false}}
	var state := previous
	if state.is_empty():
		if not entry_id.is_empty() and commands.size() == 1 and commands[0].kind == "scene":
			return {"ok": true, "value": {"state": make_scene_presentation(commands[0].id), "autosave": false}}
		state = make_scene_presentation(entry_id) if not entry_id.is_empty() else {
			"checkpoint_id": "", "scene_entry_id": "", "background": "", "portraits": [],
			"cg": "", "split_panels": false, "audio_plan_id": "", "overlays": []}
	elif not state.has("background"):
		var resolved := resolve_saved_presentation_view(previous)
		if not resolved.ok: return resolved
		state = resolved.value
		for overlay: Dictionary in state.overlays:
			if not overlay.has("slot"): overlay["slot"] = overlay.label
	const WRITES := ["scene", "background", "checkpoint"]
	var slots: Variant = null
	var autosave := false
	for command: Dictionary in commands:
		if is_same(state, previous) and command.kind in WRITES:
			state = previous.duplicate()
		match command.kind:
			"scene":
				var scene: Variant = _scene(command.id)
				state.merge(_art(scene), true)
				state.scene_entry_id = command.id
				state.split_panels = _split(scene)
			"background": state.background = command.id
			"checkpoint":
				state.checkpoint_id = command.id
				autosave = true
			"show", "hide":
				if slots == null:
					slots = {}
					for item: Dictionary in state.overlays: slots[item.slot] = item
				if command.kind == "hide":
					slots.erase(command.slot)
				else:
					var preset: Dictionary = _catalog().get("overlay_labels", _EMPTY).get(command.id, _EMPTY)
					if preset.is_empty(): return _presentation_reference_error("overlay", command.id)
					slots[command.slot] = {"slot": command.slot, "label": command.id,
						"asset_id": preset.asset_id, "rect": preset.rect}
	if slots != null:
		var overlays: Array = slots.values()
		if overlays != state.overlays:
			if is_same(state, previous): state = previous.duplicate()
			state.overlays = overlays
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
		if not _valid_rect_values(overlay.rect):
			return _presentation_reference_error("saved overlay", "rectangle")
		slots[overlay.slot] = true
	for portrait: Variant in state.portraits:
		if not portrait is String: return _presentation_reference_error("saved portrait", "shape")
	return {"ok": true, "value": state}

static func resolve_presentation(checkpoint_id: String, overlay_labels: Array) -> Dictionary:
	var catalog := _catalog()
	var checkpoints: Variant = catalog.get("presentation_checkpoints")
	if not checkpoints is Dictionary: return _presentation_reference_error("checkpoint", checkpoint_id)
	var checkpoint: Variant = checkpoints.get(checkpoint_id)
	if not checkpoint is Dictionary or not checkpoint.get("scene_entry_id") is String \
			or not checkpoint.get("audio_plan_id") is String:
		return _presentation_reference_error("checkpoint", checkpoint_id)
	var entry_id: String = checkpoint.scene_entry_id
	if not catalog.scenes.has(entry_id):
		return _presentation_reference_error("scene", entry_id)
	var overlays: Array = []
	var labels: Variant = catalog.get("overlay_labels")
	var seen := {}
	for label: Variant in overlay_labels:
		if not label is String or seen.has(label):
			return {"ok": false, "code": &"presentation_overlay_invalid", "reference": str(label)}
		if not labels is Dictionary: return _presentation_reference_error("overlay", label)
		var overlay: Variant = labels.get(label)
		if not overlay is Dictionary or not overlay.get("asset_id") is String \
				or not overlay.get("rect") is Array or overlay.rect.size() != 4:
			return _presentation_reference_error("overlay", label)
		if not _valid_rect_values(overlay.rect):
			return {"ok": false, "code": &"presentation_overlay_invalid", "reference": label}
		seen[label] = true
		overlays.append({"label": label, "asset_id": overlay.asset_id, "rect": overlay.rect})
	return {"ok": true, "value": _presentation(entry_id, checkpoint_id, checkpoint.audio_plan_id, overlays)}

static func _presentation_reference_error(kind: String, reference: String) -> Dictionary:
	return {"ok": false, "code": &"reading_content_error", "reference": reference,
		"message": "Required presentation %s is missing: %s" % [kind, reference],
		"details": {"reference_kind": kind, "reference_id": reference}}

static func get_expected_art_paths() -> Dictionary:
	var result: Dictionary = {}
	if not _placements_loaded: reload_placements()
	for asset_id: String in _assets:
		result[asset_id] = get_asset_path(asset_id)
	return result

static func get_expected_size(path: String) -> Vector2i:
	if _dimensions_by_path.is_empty():
		if not _placements_loaded: reload_placements()
		for record: Variant in _assets.values():
			if not record is Dictionary: continue
			var dimensions: Variant = record.get("size")
			if dimensions is Array and dimensions.size() == 2:
				_dimensions_by_path.get_or_add(str(record.get("path", "")), dimensions)
	var size: Variant = _dimensions_by_path.get(path)
	return Vector2i(int(size[0]), int(size[1])) if size != null else Vector2i.ZERO

static func get_daily_main_scene_paths(day: int) -> Dictionary:
	var result: Dictionary = {}
	if not _placements_loaded: reload_placements()
	for entry_id: String in _scenes:
		var record: Variant = _scenes[entry_id]
		if record is Dictionary and record.get("day") == day:
			result[entry_id] = get_asset_path(str(record.get("background", "")))
	return result

static func get_missing_art_report() -> Dictionary:
	var result: Dictionary = {}
	if not _placements_loaded: reload_placements()
	for asset_id: String in _assets:
		if get_texture(asset_id) == null:
			result[asset_id] = get_asset_path(asset_id)
	return result

static func set_overlay_info(category: String, asset_id: String, path: String,
		expected_size: Vector2i, status: String) -> void:
	_catalog().get_or_add("assets", _assets)
	var key := _key(category, asset_id)
	_gallery_textures.erase(key)
	_clear_path_indexes()
	_assets[key] = {"path": path,
		"size": [expected_size.x, expected_size.y], "status": status}
