extends Node
const TIMING := preload("res://scripts/ui/UiTiming.gd")
const EDGE := preload("res://scripts/ui/desktop/QuickStatusEdge.gd")
const BACKUP_THEME := preload("res://scripts/ui/backup/BackupTheme.gd")
const ACTIONS := {&"game_quick_save": "save", &"game_quick_load": "load"}

var edge: Label
var last_result: Dictionary = {}
var _desktop: Control
var _port: Object
var _input_owner: Object
var _admission: Callable
var _contact_cutoff := 0
var _pending_token := ""
var _source: Dictionary = {}
var _condition: Dictionary = {}
var _return_focus: WeakRef
var _return_semantic := ""
var _observed_source: Dictionary = {}
var _in_operation := false
var _foreground := true
var _focus_restore_pending := false
var _was_admitted := false
var _presentation := {}
var _pending_poll := 0.0

func configure(desktop: Control, port: Object, input_owner: Object, admission: Callable) -> bool:
	if _desktop != null or not admission.is_valid() or admission.get_argument_count() != 0: return false
	for method: String in ["get_quick_capability", "prepare_quick_action", "is_quick_condition_current", "commit_action", "cancel_action"]:
		if not is_instance_valid(port) or not port.has_method(method): return false
	for method: String in ["get_contact_generation", "get_held_contact_generation", "get_held_contact_count", "get_physical_contact_id", "observe_physical_contact", "is_source_input_admitted"]:
		if not is_instance_valid(input_owner) or not input_owner.has_method(method): return false
	for event: String in ["input_bindings_changed", "source_input_custody_changed"]:
		if not input_owner.has_signal(event): return false
	_desktop = desktop
	_port = port
	_input_owner = input_owner
	_admission = admission
	_input_owner.input_bindings_changed.connect(retain_contacts)
	_input_owner.source_input_custody_changed.connect(retain_contacts)
	return true

func _ready() -> void:
	edge = EDGE.new()
	edge.name = "QuickStatus"
	edge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desktop.desktop_canvas.add_child.call_deferred(edge)
	_desktop.visibility_changed.connect(retain_contacts)
	retain_contacts()

func _exit_tree() -> void:
	_cancel_pending()
	if is_instance_valid(edge): edge.queue_free()

func retain_contacts() -> void:
	if is_instance_valid(_input_owner): _contact_cutoff = _input_owner.get_contact_generation()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_foreground = false
		if is_instance_valid(edge): edge.set_eligible(false)
		if not _pending_token.is_empty():
			_cancel_pending()
			if is_instance_valid(_desktop._confirmation): _desktop._confirmation._finish(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: _foreground = true
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN,
			NOTIFICATION_DISABLED, NOTIFICATION_ENABLED, NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED]:
		retain_contacts()

func observe_input(event: InputEvent) -> bool:
	_input_owner.observe_physical_contact(event)
	if (event is InputEventMouseMotion or event is InputEventScreenDrag) and _input_owner.get_held_contact_count() == 0:
		return false
	if _admitted(): return true
	retain_contacts()
	return false

func handle_input(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventJoypadButton): return false
	var action := ""
	for mapped: StringName in ACTIONS:
		if InputMap.has_action(mapped) and event.is_action_pressed(mapped, false, true): action = ACTIONS[mapped]
	if action.is_empty(): return false
	var id: String = _input_owner.get_physical_contact_id(event)
	var generation: int = _input_owner.get_held_contact_generation(id)
	if generation == 0: return true
	var fresh: bool = generation > _contact_cutoff and _input_owner.get_held_contact_count() == 1
	_contact_cutoff = maxi(_contact_cutoff, generation)
	if not fresh or not _admitted(): return true
	if Input.is_action_pressed(&"ui_accept"): return true
	_desktop.get_viewport().set_input_as_handled()
	_request(action)
	return true

func _source_matches_host() -> bool:
	if not is_instance_valid(_desktop) or _desktop._host_state == null: return false
	var host: Object = _desktop._host_state
	if host is DesktopAppHostState:
		return host.matches_workspace(_desktop._day, _desktop._active_id)
	var state: Dictionary = host.get_state()
	if int(state.get("current_day", 0)) != _desktop._day: return false
	var active: Variant = state.get("active_app_id")
	return (str(active) if active != null else "") == String(_desktop._active_id)

func _source_snapshot() -> Dictionary:
	if not _source_matches_host(): return {}
	return {"day": _desktop._day, "app": String(_desktop._active_id), "desktop": _desktop.get_instance_id()}

func _base_admitted() -> bool:
	return (_foreground and is_instance_valid(_desktop) and _desktop.is_inside_tree() and _desktop.is_visible_in_tree()
		and _desktop.can_process() and DesktopTouchNavigation.focus_behavior_enabled(_desktop) and _desktop._foreground_eligible and not _desktop._restoration_failed
		and is_instance_valid(_input_owner) and _input_owner.is_source_input_admitted()
		and _admission.is_valid() and _admission.call() == true and _source_matches_host())

func _admitted() -> bool:
	if not _base_admitted() or _in_operation or not _pending_token.is_empty() or is_instance_valid(_desktop._confirmation): return false
	var app: Node = _desktop._cached_app_windows.get(_desktop._active_id)
	return not is_instance_valid(app) or not app.has_method("can_return_home") or app.can_return_home()

func _request(action: String) -> void:
	_in_operation = true
	_source = _source_snapshot()
	var focus := _desktop.get_viewport().gui_get_focus_owner()
	_return_focus = weakref(focus) if focus != null else null
	_return_semantic = ""
	_focus_restore_pending = false
	var app: Node = _desktop._cached_app_windows.get(&"backup")
	if _desktop._active_id == &"backup" and is_instance_valid(app) and focus != null and app.is_ancestor_of(focus):
		_return_semantic = app._saved_focus
	var prepared: Dictionary = _port.prepare_quick_action(action)
	_in_operation = false
	last_result = EDGE.action_outcome(prepared)
	if not _admitted() or _source_snapshot() != _source:
		if prepared.get("ok", false): _port.cancel_action(str(prepared.value.token))
		return
	if not prepared.get("ok", false):
		_publish(str(prepared.get("status_key", "unavailable")), prepared.get("condition", {}), _source)
		return
	var value: Dictionary = prepared.value
	_pending_poll = 0.0
	_pending_token = str(value.token)
	value.condition.make_read_only()
	_condition = value.condition
	if action == "load":
		edge.clear_status()
		var modal_theme := BACKUP_THEME.build(_desktop._locale, _desktop._percent, &"after_hours", 1, false, "standard", _desktop._font_style)
		var request := BackupApp.quick_load_confirmation(value.record, _desktop._locale, modal_theme)
		var shown: Dictionary = _desktop.present_confirmation(request, _confirm_load, _cancel_load)
		if not shown.get("ok", false): _cancel_load()
		return
	var token := _pending_token
	_pending_token = ""
	_in_operation = true
	var result: Dictionary = _port.commit_action(token)
	_in_operation = false
	last_result = EDGE.action_outcome(result)
	if not is_inside_tree() or not _base_admitted() or _source_snapshot() != _source: return
	if result.get("ok", false):
		edge.clear_status()
		_publish("saved", {}, _source)
		return
	var now: Dictionary = _port.get_quick_capability("save")
	_publish("unavailable", now.get("value", {}).get("condition", {}), _source)

func _confirm_load() -> void:
	var token := _pending_token
	_pending_token = ""
	if token.is_empty(): return
	if not _base_admitted() or _source_snapshot() != _source or not _port.is_quick_condition_current(_condition):
		_port.cancel_action(token)
		_restore_focus()
		return
	_in_operation = true
	var result: Dictionary = _port.commit_action(token)
	_in_operation = false
	last_result = EDGE.action_outcome(result)
	if result.get("ok", false) or not is_inside_tree() or not _base_admitted(): return
	_restore_focus()
	var now: Dictionary = _port.get_quick_capability("load")
	_publish("unavailable", now.get("value", {}).get("condition", {}), _source)

func _cancel_pending() -> void:
	if not _pending_token.is_empty() and is_instance_valid(_port): _port.cancel_action(_pending_token)
	_pending_token = ""

func _cancel_load() -> void:
	_cancel_pending()
	_restore_focus()

func _restore_focus() -> void:
	_focus_restore_pending = false
	if not _foreground:
		_focus_restore_pending = is_instance_valid(_desktop) and _source_snapshot() == _source
		return
	if not _base_admitted() or _source_snapshot() != _source: return
	var focus: Control = _return_focus.get_ref() as Control if _return_focus != null else null
	if (is_instance_valid(focus) and not focus.is_queued_for_deletion() and focus.is_visible_in_tree() and focus.can_process()
		and focus.get_focus_mode_with_override() != Control.FOCUS_NONE):
		focus.grab_focus()
		return
	var app: Node = _desktop._cached_app_windows.get(&"backup")
	if _source.app == "backup" and is_instance_valid(app) and app.can_return_home():
		app.restore_quick_focus(_return_semantic)

func _publish(key: String, condition: Dictionary, source: Dictionary) -> void:
	if (condition.is_empty() and key != "saved") or not is_instance_valid(edge): return
	_refresh_edge()
	condition.make_read_only()
	edge.publish_status(StringName(key), {"condition": condition, "source": source}, func() -> bool:
		return is_instance_valid(_port) and _source_snapshot() == source \
			and (condition.is_empty() or _port.is_quick_condition_current(condition)))

func _process(delta: float) -> void:
	if not is_instance_valid(edge) or not edge.is_inside_tree(): return
	if _focus_restore_pending and _foreground: _restore_focus()
	var current_source := _source_snapshot()
	if current_source != _observed_source:
		_observed_source = current_source
		retain_contacts()
		if not edge.matches_source(current_source): edge.clear_status()
	var admitted := _admitted()
	if admitted != _was_admitted:
		retain_contacts()
		_was_admitted = admitted
	_pending_poll += delta
	if not _pending_token.is_empty():
		var stale := not _base_admitted() or _source_snapshot() != _source
		if TIMING.periods(_pending_poll, TIMING.VALIDATION_INTERVAL) > 0:
			_pending_poll = TIMING.remainder(_pending_poll, TIMING.VALIDATION_INTERVAL)
			stale = stale or not _port.is_quick_condition_current(_condition)
		if stale:
			_cancel_pending()
			if is_instance_valid(_desktop._confirmation): _desktop._confirmation._finish(false)
	if not edge.key.is_empty(): _refresh_edge()

func _refresh_edge() -> void:
	var rect: Rect2 = _desktop.quick_status_safe_rect()
	edge.position = rect.position
	edge.size = rect.size
	var presentation := {"locale": _desktop._locale, "percent": _desktop._percent, "font_style": _desktop._font_style, "theme": _desktop.theme}
	if _presentation != presentation:
		_presentation = presentation
		edge.set_presentation(presentation.locale, presentation.percent, presentation.font_style)
		edge.theme = _desktop.theme
	edge.set_eligible(_admitted() and rect.has_area())
