extends Node
const COORDINATOR := preload("res://scripts/application/lifecycle/ApplicationLifecycleCoordinator.gd")
const SURFACE := preload("res://scenes/overlay/PauseSurface.tscn")
const EXIT := preload("res://scripts/application/desktop/SessionExitCoordinator.gd")
const BACKUP := preload("res://scenes/apps/BackupApp.tscn")
const BACKUP_PORT := preload("res://scripts/application/lifecycle/PauseBackupPresentationPort.gd")
const SETTINGS := preload("res://scenes/apps/SettingsApp.tscn")
const CAPTION := preload("res://scripts/ui/witnessed/WitnessedCaptionLayer.gd")
const QUICK := preload("res://scripts/ui/pause/PauseQuickCommands.gd")

var _services: Dictionary = {}
var _router: Object
var coordinator: Node
var surface: Control
var last_result: Dictionary = {}
var _layer: CanvasLayer
var _scene: Control
var _caption: Node
var _caption_anchor: Dictionary = {}
var _view_anchor: Dictionary = {}
var _captured_source: Dictionary = {}
var _handle: Dictionary = {}:
	set(value):
		_handle = value
		set_process_unhandled_input(not value.is_empty())
var _exit: RefCounted
var _backup_port: RefCounted
var _busy := false
var _loading := false
var _pending_scene_load := ""
var _scene_load_waiting := false
var _requested_caption: Node
var _history_caption: Node
var _direct_quick_load := false
var _quick_commands: Node

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	set_process_unhandled_input(not _handle.is_empty())

func configure(services: Dictionary, router: Object) -> Dictionary:
	if not _services.is_empty(): return _failure(&"pause_already_configured")
	for key: String in ["game_state", "saves", "bridge", "input", "audio", "gate", "profile", "localization"]:
		if not is_instance_valid(services.get(key)): return _failure(&"invalid_pause_dependency")
	services.make_read_only()
	_services = services
	_router = router
	coordinator = COORDINATOR.new()
	add_child(coordinator)
	var configured: Dictionary = coordinator.configure(self, _services.bridge, _services.input, _services.audio, _services.gate, router)
	if not configured.get("ok", false): return configured
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	surface = SURFACE.instantiate()
	_layer.add_child(surface)
	surface.continue_requested.connect(request_continue)
	surface.return_confirmed.connect(request_return)
	surface.preview_requested.connect(_preview_backup_host)
	surface.entry_admission = _admit_surface_entry
	_services.profile.preference_changed.connect(_preferences_changed)
	_services.localization.locale_changed.connect(_locale_changed)
	return {"ok": true}

func _unhandled_input(event: InputEvent) -> void:
	if _handle.is_empty() or is_instance_valid(_history_caption): return
	if is_instance_valid(_quick_commands) and _quick_commands.handle_input(event):
		get_viewport().set_input_as_handled()

func open_scene_settings() -> Dictionary:
	return await _open_scene_sheet(&"settings", &"")

func open_scene_backup(mode: String) -> Dictionary:
	if mode not in ["save", "load", "backup"]: return _failure(&"scene_sheet_mode_invalid")
	return await _open_scene_sheet(&"backup", StringName(mode))

func _open_scene_sheet(host: StringName, mode: StringName) -> Dictionary:
	if _router == null or _router.get_current_route_id() != "scene":
		return _failure(&"scene_sheet_unavailable")
	var opened: Dictionary = await request_pause(false)
	if not opened.get("ok", false): return opened
	if mode == &"save":
		if not can_save_backup():
			var refusal := _failure(&"pause_save_unavailable")
			refusal["details"] = {"frontier_present": not _captured_source.get("frontier", {}).is_empty(),
				"capture_provider": (_services.get("backup_capture", Callable()) as Callable).is_valid(),
				"scene_owner": _reading_save_owner_available(),
				"caption_present": is_instance_valid(_caption),
				"reading_checkpoint": _services.bridge.capture_reading_checkpoint(false),
				"admission": _backup_admission()}
			await request_continue()
			last_result = refusal
			return refusal
		var prepared: Dictionary = prepare_backup_save()
		if not prepared.get("ok", false):
			await request_continue()
			last_result = prepared
			return prepared
	if host == &"settings": _ensure_settings_host()
	if not surface.open_direct_host(host, mode):
		await request_continue()
		last_result = _failure(&"scene_sheet_unavailable")
		return last_result
	last_result = {"ok": true, "value": {"opened": true}}
	return last_result

func _input(event: InputEvent) -> void:
	if is_instance_valid(_quick_commands): _quick_commands.observe_input(event)

func _quick_input_admitted() -> bool:
	return not _handle.is_empty() and not _busy and not _loading and _history_caption == null \
		and coordinator.is_suspended()

func _quick_source() -> Dictionary:
	if _handle.is_empty() or not is_instance_valid(_scene) or _scene != get_tree().current_scene: return {}
	return {"handle": _handle.handle_id, "scene_id": _scene.get_instance_id(), "source": _captured_source}

func can_open_witnessed_backup_load(caption: Node) -> bool:
	return _can_open_witnessed_surface(caption)

func _can_open_witnessed_surface(caption: Node) -> bool:
	if _services.is_empty() or not is_inside_tree() or _busy or _loading \
			or not _handle.is_empty() or get_tree().paused:
		return false
	if not is_instance_valid(caption) or caption.get_script() != CAPTION \
			or not caption.is_inside_tree() or caption.is_queued_for_deletion() \
			or caption.get_viewport() != get_viewport():
		return false
	if caption.is_reading_recovery_active(): return false
	var canvas: Control = caption.get("canvas")
	var scene := get_tree().current_scene as Control
	if not is_instance_valid(canvas) or not canvas.is_visible_in_tree() \
			or scene == null or scene.is_queued_for_deletion() or not scene.is_visible_in_tree():
		return false
	if _router.get_current_route_id() != "scene" \
			or not _services.bridge.has_active_playback() \
			or not _services.input.is_source_input_admitted():
		return false
	return _services.gate.guard_external(&"universal_pause").get("ok", false)

func open_witnessed_backup_load(caption: Node) -> Dictionary:
	if not can_open_witnessed_backup_load(caption): return _failure(&"pause_backup_unavailable")
	return await open_scene_backup("load")

func open_witnessed_quick_load(caption: Node) -> Dictionary:
	if not can_open_witnessed_backup_load(caption): return _failure(&"pause_load_unavailable")
	if _find_caption(get_tree().root) != caption: return _failure(&"pause_source_changed")
	_requested_caption = caption
	var opened: Dictionary = await request_pause(false)
	_requested_caption = null
	if not opened.get("ok", false): return opened
	if not is_instance_valid(caption) or _caption != caption or not can_load_backup() \
			or not is_instance_valid(_quick_commands): return _failure(&"pause_source_changed")
	if not surface.open_direct_host(&"backup", &"load"):
		await request_continue()
		return _failure(&"scene_sheet_unavailable")
	var requested: Dictionary = _quick_commands.request_load()
	if not requested.get("ok", false):
		var resumed: Dictionary = await request_continue()
		return requested if resumed.get("ok", false) else resumed
	_direct_quick_load = true
	return requested

func _direct_quick_cancelled() -> void:
	if not _direct_quick_load: return
	_direct_quick_load = false
	await request_continue()

func _direct_quick_finished() -> void:
	_direct_quick_load = false

func project_witnessed_controls(caption: Node, bridge: Object) -> Dictionary:
	if not is_instance_valid(bridge) or bridge != _services.get("bridge"): return {}
	var can_load := _can_open_witnessed_surface(caption)
	var can_capture := can_load and _can_capture_witnessed_checkpoint()
	return {"load": can_load, "history": can_capture, "save": can_capture and _has_witnessed_save_owner()}

func _can_capture_witnessed_checkpoint() -> bool:
	return _services.bridge.has_method("can_capture_reading_checkpoint") \
		and _services.bridge.can_capture_reading_checkpoint()

func _has_witnessed_save_owner() -> bool:
	return _reading_save_owner_available() and (_services.get("backup_capture", Callable()) as Callable).is_valid()

func can_open_witnessed_backup_save(caption: Node) -> bool:
	return _can_open_witnessed_surface(caption) and _has_witnessed_save_owner() and _can_capture_witnessed_checkpoint()

func _reading_save_owner_available() -> bool:
	return _router.capture_scene_host_projection(get_tree().current_scene).get("ok", false)

func open_witnessed_backup_save(caption: Node) -> Dictionary:
	if not can_open_witnessed_backup_save(caption): return _failure(&"pause_save_unavailable")
	return await open_scene_backup("save")

func can_open_witnessed_history(caption: Node) -> bool:
	return _can_open_witnessed_surface(caption) and _can_capture_witnessed_checkpoint()

func open_witnessed_history(caption: Node) -> Dictionary:
	if not can_open_witnessed_history(caption): return _failure(&"pause_history_unavailable")
	if _find_caption(get_tree().root) != caption: return _failure(&"pause_source_changed")
	_requested_caption = caption
	_history_caption = caption
	var opened: Dictionary = await request_pause(false)
	_requested_caption = null
	if not opened.get("ok", false):
		_history_caption = null
		return opened
	if not is_instance_valid(caption) or _caption != caption:
		_history_caption = null
		surface.open_surface()
		return _failure(&"pause_source_changed")
	return {"ok": true, "value": {"opened": true}}

func is_witnessed_history_open(caption: Node) -> bool:
	return is_instance_valid(caption) and _history_caption == caption and not _handle.is_empty()

func close_witnessed_history(caption: Node) -> Dictionary:
	if not is_witnessed_history_open(caption): return _failure(&"pause_history_unavailable")
	return await request_continue()

func request_pause(show_surface: bool = true) -> Dictionary:
	if _busy or not _handle.is_empty(): return _failure(&"pause_busy")
	var source := capture_pause_source()
	if not source.get("ok", false): return source
	_scene = get_tree().current_scene as Control
	_captured_source = source.value
	var bound: Dictionary = coordinator.bind_source(_scene, self)
	if not bound.get("ok", false): return bound
	_exit = EXIT.new()
	var configured: Dictionary = _exit.configure(_services.game_state, _router, _services.gate)
	if not configured.get("ok", false): return configured
	configured = _exit.configure_retirement(Callable(self, "_retire_pause"))
	if not configured.get("ok", false): return configured
	_busy = true
	last_result = await coordinator.request_pause(&"production_pause")
	_busy = false
	if not last_result.get("ok", false):
		var state: Dictionary = coordinator.get_state()
		if state.value.state != &"Recovery": return last_result
		_handle = state.value.handle
	else:
		_handle = last_result.value
	_ensure_hosts(show_surface or not last_result.get("ok", false))
	_refresh_presentation()
	if show_surface or not last_result.get("ok", false): surface.open_surface()
	return last_result

func request_continue() -> Dictionary:
	if _busy or _handle.is_empty(): return _failure(&"pause_busy")
	_busy = true
	surface.set_interactive(false)
	last_result = await coordinator.request_resume(_handle)
	_busy = false
	if last_result.get("ok", false):
		surface.close_surface()
		_handle = {}
		_captured_source = {}
		_history_caption = null
		_direct_quick_load = false
	surface.set_interactive(true)
	return last_result

func request_return() -> Dictionary:
	if _busy or _handle.is_empty() or _exit == null: return _failure(&"pause_busy")
	var state: Dictionary = coordinator.get_state()
	if state.value.state == &"Suspended":
		var admitted: Dictionary = coordinator.request_lifecycle_command(&"pause.return")
		if not admitted.get("ok", false): return admitted
	elif state.value.state not in [&"Retiring", &"Retired"]:
		return _failure(&"pause_busy")
	_busy = true
	surface.set_interactive(false)
	last_result = _exit.return_to_title()
	_busy = false
	if last_result.get("ok", false):
		last_result = coordinator.finish_retirement(_handle)
		if last_result.get("ok", false):
			surface.close_surface()
			_handle = {}
			_captured_source = {}
	elif coordinator.get_state().value.state in [&"Retiring", &"Retired"]:
		surface.retain_return_retry()
	surface.set_interactive(true)
	return last_result

func _retire_pause() -> Dictionary:
	return coordinator.retire_suspended_source(_handle)

func capture_pause_source() -> Dictionary:
	if _services.is_empty() or not is_inside_tree(): return _failure(&"pause_source_unavailable")
	var scene := get_tree().current_scene as Control
	if scene == null or scene.is_queued_for_deletion(): return _failure(&"pause_source_unavailable")
	if _router.get_current_route_id() != "scene": return _failure(&"pause_source_unavailable")
	if _find_caption(get_tree().root, true) != null: return _failure(&"pause_recovery_active")
	var guarded: Dictionary = _services.gate.guard_external(&"universal_pause")
	if not guarded.get("ok", false): return guarded
	var session: Dictionary = _services.game_state.capture_live_session()
	if not session.get("ok", false): return session
	var admitted: Dictionary = _services.game_state.validate_live_session(session.value)
	if not admitted.get("ok", false): return admitted
	var host: Dictionary = _router.capture_scene_host_projection(scene)
	if not host.get("ok", false): return _failure(&"pause_source_unavailable")
	var source: Dictionary = host.value
	source["session"] = session.value
	var frontier: Dictionary = _services.bridge.capture_pause_frontier()
	if not frontier.get("ok", false): return frontier
	source["frontier"] = frontier.value
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(source)
	return {"ok": true, "value": source}

func capture_pause_view(source: Dictionary) -> Dictionary:
	if source != _captured_source or not is_instance_valid(_scene): return _failure(&"pause_source_changed")
	var focused := get_viewport().gui_get_focus_owner()
	_view_anchor = {"scene_id": _scene.get_instance_id(), "visible": _scene.visible,
		"focus_id": focused.get_instance_id() if focused != null and (_scene == focused or _scene.is_ancestor_of(focused)) else 0}
	_caption = _find_caption(get_tree().root)
	if _caption == null: return _failure(&"pause_view_unavailable")
	if _requested_caption != null and _caption != _requested_caption: return _failure(&"pause_source_changed")
	var captured: Dictionary = _caption.capture_pause_view(source)
	if not captured.get("ok", false): return captured
	_caption_anchor = captured.value
	_view_anchor.make_read_only()
	return {"ok": true, "value": _view_anchor}

func cover_pause_view(anchor: Dictionary) -> bool:
	if not _valid_anchor(anchor): return false
	if is_instance_valid(_caption) and not _caption.cover_pause_view(_caption_anchor): return false
	_scene.hide()
	return true

func restore_pause_view(anchor: Dictionary) -> bool:
	if not _valid_anchor(anchor): return false
	_scene.visible = bool(anchor.visible)
	if is_instance_valid(_caption) and not _caption.restore_pause_view(_caption_anchor): return false
	var focused: Object = instance_from_id(int(anchor.focus_id)) if int(anchor.focus_id) != 0 else null
	if focused is Control and focused.is_visible_in_tree() and focused.get_focus_mode_with_override() != Control.FOCUS_NONE:
		focused.grab_focus()
	return true

func _valid_anchor(anchor: Dictionary) -> bool:
	return is_same(anchor, _view_anchor) and is_instance_valid(_scene) and _scene == get_tree().current_scene \
		and not _scene.is_queued_for_deletion() and _scene.get_instance_id() == anchor.get("scene_id")

func _find_caption(node: Node, recovery_only: bool = false) -> Node:
	if node is Viewport and node != get_viewport(): return null
	if _caption_matches(node, recovery_only): return node
	var layers := node.get_tree().get_nodes_in_group(CAPTION.PAUSE_LOOKUP_GROUP) if node.is_inside_tree() \
		else node.find_children("*", "DialogicLayoutLayer", true, false)
	for layer in layers:
		if not node.is_ancestor_of(layer): continue
		if not _caption_matches(layer, recovery_only): continue
		var descendant := layer
		while descendant != node:
			var parent := descendant.get_parent()
			if (descendant is Viewport and descendant != get_viewport()) or not parent.get_children().has(descendant):
				break
			descendant = parent
		if descendant == node: return layer
	return null

func _caption_matches(node: Node, recovery_only: bool) -> bool:
	if node.get_script() != CAPTION: return false
	var canvas: Control = node.get("canvas")
	return is_instance_valid(canvas) and canvas.is_visible_in_tree() \
		and (not recovery_only or node.is_reading_recovery_active())

func _ensure_hosts(include_settings: bool = true) -> void:
	if include_settings: _ensure_settings_host()
	if _backup_port != null: return
	_backup_port = BACKUP_PORT.new()
	_backup_port.configure_pause(_services.saves, self)
	var backup: Control = BACKUP.instantiate()
	surface.set_host(&"backup", backup)
	backup.configure_backup(_backup_port, _services.localization, _services.profile, &"after_hours", 1, false)
	_quick_commands = QUICK.new()
	if _quick_commands.configure(surface, _backup_port, _services.input, _quick_input_admitted, _quick_source):
		add_child(_quick_commands)
		_quick_commands.load_cancelled.connect(_direct_quick_cancelled)
		_quick_commands.load_finished.connect(_direct_quick_finished)
	else:
		_quick_commands.free()
		_quick_commands = null

func _ensure_settings_host() -> void:
	if surface._hosts.has(&"settings"): return
	var settings: Control = SETTINGS.instantiate()
	var settings_services := {"profile": _services.profile, "localization": _services.localization,
		"input": _services.input, "audio": _services.audio, "volume": _services.audio}
	settings_services.merge(_services.get("settings_services", {}))
	settings.get_node("SettingsContent").configure_services(settings_services)
	surface.set_host(&"settings", settings)


func _backup_admission() -> Dictionary:
	if _history_caption != null: return _failure(&"pause_backup_unavailable")
	if _loading:
		var current := capture_pause_source()
		return {"ok": true} if current.get("ok", false) and current.value == _captured_source else _failure(&"pause_source_changed")
	if _handle.is_empty() or _busy: return _failure(&"pause_backup_unavailable")
	return coordinator.request_lifecycle_command(&"pause.backup")

func can_save_backup() -> bool:
	var capture: Callable = _services.get("backup_capture", Callable())
	return not _captured_source.is_empty() and capture.is_valid() and _reading_save_owner_available() \
		and is_instance_valid(_caption) and is_instance_valid(_caption.caption_text) \
		and _services.bridge.can_capture_reading_checkpoint() and _backup_admission().get("ok", false)

func _admit_surface_entry(action: StringName) -> bool:
	if action != &"backup": return true
	last_result = prepare_backup_save()
	return last_result.get("ok", false)


func prepare_backup_save() -> Dictionary:
	var admitted := _backup_admission()
	if not admitted.get("ok", false): return admitted
	if not can_save_backup(): return {"ok": true}
	var checkpoint: Dictionary = _services.bridge.capture_reading_checkpoint(false)
	if not checkpoint.get("ok", false): return checkpoint
	if checkpoint.value.get("reading_session", {}).get("boundary") == "control": return {"ok": true}
	var completed: Dictionary = _caption.complete_pause_reading_reveal(
		_caption_anchor, _services.bridge, _handle)
	if not completed.get("ok", false): return completed
	return _backup_admission()


func capture_backup_checkpoint_inputs() -> Dictionary:
	if not can_save_backup(): return _failure(&"pause_save_unavailable")
	var checkpoint: Dictionary = _services.bridge.capture_reading_checkpoint(false)
	if not checkpoint.get("ok", false): return checkpoint
	var prior: Dictionary = _services.game_state.capture_dating_challenge_state()
	if not prior.get("ok", false): return prior
	var captured: Variant = (_services.backup_capture as Callable).call()
	if not captured is Dictionary or not captured.get("ok", false):
		return captured if captured is Dictionary else _failure(&"invalid_backup_capture")
	var inputs: Dictionary = captured.get("value", {})
	var reading_matches: bool = _services.bridge.matches_reading_checkpoint(checkpoint.value)
	var record_matches: bool = _services.game_state.matches_dating_challenge_state(prior.value)
	if inputs.get("route_id") != "scene" \
			or inputs.get("snapshot_input", {}).get("lifecycle", {}).get("run_id") != _captured_source.session.get("run_id") \
			or inputs.get("dialogic_checkpoint") != checkpoint.value \
			or not reading_matches \
			or not record_matches \
			or inputs.get("snapshot_input", {}).get("gameplay", {}).get("route_context", {}).get("active_dating_challenge", {}) != prior.value \
			or not _backup_admission().get("ok", false):
		return _failure(&"pause_source_changed")
	return {"ok": true, "value": inputs}

func can_load_backup() -> bool:
	return not _captured_source.is_empty() and _backup_admission().get("ok", false)


func capture_restore_destination_session() -> Dictionary:
	var captured: Dictionary = _services.game_state.capture_live_session()
	if not captured.get("ok", false): return captured
	if not _services.gate.is_internal_owner_active(&"restore"):
		var valid: Dictionary = _services.game_state.validate_live_session(captured.value)
		if not valid.get("ok", false): return valid
	return captured

func release_for_backup_load() -> Dictionary:
	if not can_load_backup(): return _failure(&"pause_load_unavailable")
	_busy = true
	surface.set_interactive(false)
	var released: Dictionary = coordinator.begin_restore_handoff(_handle)
	if not released.get("ok", false):
		_busy = false
		surface.set_interactive(true)
		return released
	_loading = true
	return {"ok": true}

func finish_backup_load(result: Dictionary) -> Dictionary:
	if not _loading: return _failure(&"pause_load_unavailable")
	if result.get("code") == &"scene_activation_pending":
		result = await _await_scene_backup_load(result)
	if not result.get("ok", false) and (result.get("recovery_required", false) \
			or result.get("committed", false) or result.get("fatal", false) or result.get("code") == &"APPLICATION_FATAL"):
		last_result = {"ok": false, "code": &"pause_load_recovery_required", "recovery_required": true,
			"details": {"cause": result}}
		return last_result
	var destination: Dictionary = capture_restore_destination_session()
	var changed: bool = destination.get("ok", false) and destination.value != _captured_source.session
	if result.get("ok", false) and changed:
		var trusted_load := str(result.get("value", {}).get("transaction_id", "")).begins_with("scene_load:")
		var completed: Dictionary = await coordinator.complete_restore_handoff(_handle, trusted_load)
		if completed.get("ok", false):
			surface.close_surface()
			_handle = {}
			_captured_source = {}
			_loading = false
			_busy = false
			surface.set_interactive(true)
			return result
		last_result = {"ok": false, "code": &"pause_load_recovery_required", "recovery_required": true,
			"details": {"cause": completed}}
		return last_result
	var source := capture_pause_source()
	if not changed and source.get("ok", false) and source.value == _captured_source:
		var cancelled: Dictionary = coordinator.cancel_restore_handoff(_handle)
		if cancelled.get("ok", false):
			_loading = false
			_busy = false
			surface.set_interactive(true)
			return result if not result.get("ok", false) else _failure(&"pause_load_not_activated")
	last_result = {"ok": false, "code": &"pause_load_recovery_required", "recovery_required": true,
		"details": {"cause": result}}
	return last_result


func _await_scene_backup_load(pending: Dictionary) -> Dictionary:
	var operation_id := str(pending.get("transaction_id", ""))
	if operation_id.is_empty() or _scene_load_waiting \
			or (not _pending_scene_load.is_empty() and _pending_scene_load != operation_id) \
			or not _services.saves.has_method("retry_scene_activation") \
			or not _services.saves.has_method("capture_scene_restore_activation"):
		return {"ok": false, "code": &"pause_scene_activation_unproven", "recovery_required": true,
			"transaction_id": _pending_scene_load if not _pending_scene_load.is_empty() else operation_id}
	var handle := _handle
	var source := _captured_source
	_pending_scene_load = operation_id
	_scene_load_waiting = true
	var result := pending
	while result.get("code") == &"scene_activation_pending":
		await get_tree().process_frame
		if not _loading or _handle != handle or _captured_source != source or _pending_scene_load != operation_id:
			_scene_load_waiting = false
			return {"ok": false, "code": &"pause_source_changed", "recovery_required": true, "transaction_id": operation_id}
		result = _services.saves.retry_scene_activation(operation_id)
	_scene_load_waiting = false
	if not result.get("ok", false):
		var recovery := result.merged({"recovery_required": true, "transaction_id": operation_id}, true)
		preload("res://scripts/domain/ReadOnlyData.gd").freeze(recovery)
		return recovery
	var acknowledged: Dictionary = _services.saves.capture_scene_restore_activation(operation_id)
	var live: Dictionary = _services.game_state.capture_live_session()
	if not acknowledged.get("ok", false) or not live.get("ok", false) \
			or not live.value.get("active", false):
		return {"ok": false, "code": &"pause_scene_activation_unproven", "recovery_required": true, "transaction_id": operation_id}
	_pending_scene_load = ""
	return result

func _refresh_presentation() -> void:
	if surface == null: return
	var locale: String = str(_services.profile.get_preference("preferences.language.primary_locale_id", "en")).replace("_", "-")
	var percent: int = int(_services.profile.get_preference("preferences.accessibility.text_size", 100))
	var config: Dictionary = _services.game_state.get_run_configuration()
	var palette := "Midnight" if config.get("value", {}).get("dark_mode", false) else "AfterHours"
	surface.configure_presentation(locale, percent, palette,
		bool(_services.profile.get_preference("preferences.accessibility.high_contrast", false)),
		str(_services.profile.get_preference("preferences.accessibility.colour_differentiation", "standard")),
		bool(_services.profile.get_preference("preferences.accessibility.large_targets", false)),
		str(_services.profile.get_preference("preferences.accessibility.font_style", "pixel")))
	var copy := {}
	for key: String in surface.COPY_KEYS:
		copy[key] = _services.localization.t("ui.pause." + key)
	surface.configure_copy(copy)

func _preferences_changed(_path: Variant, _value: Variant) -> void: _refresh_presentation()
func _locale_changed(_locale: Variant) -> void: _refresh_presentation()
static func _failure(code: StringName) -> Dictionary: return {"ok": false, "code": code}

func _preview_backup_host(action: StringName) -> void:
	if action != &"backup": return
	var backup: Control = surface._hosts.get(&"backup")
	if is_instance_valid(backup) and not backup._projection_valid:
		backup.refresh_view()
