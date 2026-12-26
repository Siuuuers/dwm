extends Node
signal load_cancelled
signal load_finished
const TIMING := preload("res://scripts/ui/UiTiming.gd")
const EDGE := preload("res://scripts/ui/desktop/QuickStatusEdge.gd")
const BACKUP_THEME := preload("res://scripts/ui/backup/BackupTheme.gd")
const ACTIONS := {&"game_quick_save": "save", &"game_quick_load": "load"}

class WindowContacts extends Node:
	var _owner: Object
	var _retire: Callable
	func _init(owner: Object, retire: Callable) -> void:
		_owner = owner
		_retire = retire
		process_mode = Node.PROCESS_MODE_ALWAYS
	func _input(event: InputEvent) -> void:
		if not is_instance_valid(_owner): return
		_owner.observe_physical_contact(event)
		if _retire.is_valid(): _retire.call()

var edge: Label
var last_result: Dictionary = {}
var _surface: Control
var _port: Object
var _input_owner: Object
var _admission: Callable
var _source_reader: Callable
var _contact_cutoff := 0
var _source: Dictionary = {}
var _condition: Dictionary = {}
var _pending_token := ""
var _confirmation: Control
var _return_focus: WeakRef
var _return_host: StringName = &""
var _return_semantic := ""
var _focus_restore_pending := false
var _in_operation := false
var _foreground := true
var _was_admitted := false
var _observed_source: Dictionary = {}
var _presentation: Dictionary = {}
var _pending_poll := 0.0

func configure(surface: Control, port: Object, input_owner: Object,
		admission: Callable, source_reader: Callable) -> bool:
	if _surface != null or not is_instance_valid(surface) or not admission.is_valid() \
			or not source_reader.is_valid(): return false
	for method: String in ["get_quick_capability", "prepare_quick_action", "is_quick_condition_current", "commit_action", "cancel_action"]:
		if not is_instance_valid(port) or not port.has_method(method): return false
	for method: String in ["get_contact_generation", "get_held_contact_generation", "get_held_contact_count", "get_physical_contact_id", "observe_physical_contact"]:
		if not is_instance_valid(input_owner) or not input_owner.has_method(method): return false
	for event: String in ["input_bindings_changed", "source_input_custody_changed"]:
		if not input_owner.has_signal(event): return false
	_surface = surface
	_port = port
	_input_owner = input_owner
	_admission = admission
	_source_reader = source_reader
	_input_owner.input_bindings_changed.connect(retain_contacts)
	_input_owner.source_input_custody_changed.connect(retain_contacts)
	_surface.visibility_changed.connect(_on_surface_visibility_changed)
	var settings: Node = _surface._hosts.get(&"settings")
	if is_instance_valid(settings): _retain_on_window_custody(settings)
	process_mode = Node.PROCESS_MODE_ALWAYS
	return true

func _retain_on_window_custody(node: Node) -> void:
	if node is Window:
		node.visibility_changed.connect(retain_contacts)
		var observer := WindowContacts.new(_input_owner, retain_contacts)
		observer.name = "PauseQuickWindowContacts"
		node.add_child(observer)
	for child: Node in node.get_children(true):
		_retain_on_window_custody(child)

func _ready() -> void:
	edge = EDGE.new()
	edge.name = "PauseQuickStatus"
	edge.position = Vector2(32, 544)
	edge.size = Vector2(416, 144)
	_surface.add_child(edge)
	retain_contacts()

func _exit_tree() -> void:
	_cancel_pending()
	if is_instance_valid(edge): edge.queue_free()

func _on_surface_visibility_changed() -> void:
	retain_contacts()
	if _surface.is_visible_in_tree(): set_process(true)

func retain_contacts() -> void:
	if is_instance_valid(_input_owner): _contact_cutoff = _input_owner.get_contact_generation()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_foreground = false
		if is_instance_valid(edge): edge.set_eligible(false)
		_cancel_pending()
		if is_instance_valid(_confirmation): _confirmation._finish(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: _foreground = true
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN,
			NOTIFICATION_DISABLED, NOTIFICATION_ENABLED]: retain_contacts()

func _base_admitted() -> bool:
	return _foreground and _source_owned()

func _source_owned() -> bool:
	return is_instance_valid(_surface) and _surface.is_visible_in_tree() \
		and _surface.can_process() and _admission.is_valid() and bool(_admission.call()) \
		and not _current_source().is_empty()

func _admitted(action: String) -> bool:
	return _base_admitted() and not _in_operation and _pending_token.is_empty() \
		and _surface.quick_input_admitted(action)

func _current_source() -> Dictionary:
	return _source_reader.call() if _source_reader.is_valid() else {}

func observe_input(event: InputEvent) -> void:
	_input_owner.observe_physical_contact(event)
	if (event is InputEventMouseMotion or event is InputEventScreenDrag) and _input_owner.get_held_contact_count() == 0:
		return
	if not _admitted("save"): retain_contacts()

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
	if not fresh or not _admitted(action): return true
	_surface.get_viewport().set_input_as_handled()
	_request(action)
	return true

func request_load() -> Dictionary:
	if not _admitted("load"): return {"ok": false, "code": &"pause_load_unavailable"}
	var prepared := _request("load")
	if not _pending_token.is_empty() and is_instance_valid(_confirmation):
		return {"ok": true, "value": {"opened": true}}
	return prepared if not prepared.get("ok", false) \
		else {"ok": false, "code": &"pause_load_unavailable"}

func _request(action: String) -> Dictionary:
	_source = _current_source()
	var focus := _surface.get_viewport().gui_get_focus_owner()
	_return_focus = weakref(focus) if focus != null else null
	_return_host = _surface.entered_action
	_return_semantic = ""
	_focus_restore_pending = false
	var settings: Control = _surface._hosts.get(&"settings")
	if action == "load" and _return_host == &"settings" and is_instance_valid(settings):
		settings.remember_focus()
	var backup: Control = _surface._hosts.get(&"backup")
	if _return_host == &"backup" and is_instance_valid(backup) and focus != null and backup.is_ancestor_of(focus):
		_return_semantic = backup._saved_focus
	_in_operation = true
	var prepared: Dictionary = _port.prepare_quick_action(action)
	_in_operation = false
	last_result = EDGE.action_outcome(prepared)
	if not _admitted(action) or _current_source() != _source:
		if prepared.get("ok", false): _port.cancel_action(str(prepared.value.token))
		return prepared
	if not prepared.get("ok", false):
		_publish(str(prepared.get("status_key", "unavailable")), prepared.get("condition", {}), _source)
		return prepared
	_pending_poll = 0.0
	_pending_token = str(prepared.value.token)
	prepared.value.condition.make_read_only()
	_condition = prepared.value.condition
	if action == "load":
		edge.clear_status()
		var modal_theme := BACKUP_THEME.build_scene(_surface._locale, _surface._percent,
			&"midnight" if _surface._palette == "Midnight" else &"after_hours",
			_surface._high_contrast, _surface._colour_preset, _surface._font_style)
		var request := BackupApp.quick_load_confirmation(prepared.value.record, _surface._locale, modal_theme)
		var shown: Dictionary = _surface.present_quick_confirmation(request, _confirm_load, _cancel_load)
		if shown.get("ok", false): _confirmation = shown.value.confirmation
		else: _cancel_load()
		return prepared
	_commit("save")
	return prepared

func _confirm_load() -> void:
	_confirmation = null
	if not _base_admitted() or _current_source() != _source or not _port.is_quick_condition_current(_condition):
		_cancel_load()
		return
	_commit("load")

func _commit(action: String) -> void:
	var token := _pending_token
	_pending_token = ""
	if token.is_empty(): return
	_in_operation = true
	var result: Dictionary = await _port.commit_action(token)
	_in_operation = false
	last_result = EDGE.action_outcome(result)
	if action == "load": load_finished.emit()
	if action == "load" and result.get("ok", false): return
	if not is_inside_tree() or not _source_owned(): return
	if action == "save" and _current_source() != _source: return
	if action == "load":
		var restored := _current_source()
		if restored.get("scene_id") != _source.get("scene_id") or restored.get("source") != _source.get("source"): return
		_source = restored
	if action == "save" and result.get("ok", false):
		edge.clear_status()
		_publish("saved", {}, _source)
		return
	var now: Dictionary = _port.get_quick_capability(action)
	_publish("unavailable", now.get("value", {}).get("condition", {}), _current_source())
	if action == "load": _restore_focus()

func _cancel_pending() -> void:
	if not _pending_token.is_empty() and is_instance_valid(_port): _port.cancel_action(_pending_token)
	_pending_token = ""

func _cancel_load() -> void:
	_confirmation = null
	_cancel_pending()
	_restore_focus()
	load_cancelled.emit()

func _restore_focus() -> void:
	_focus_restore_pending = false
	if not _foreground:
		_focus_restore_pending = is_instance_valid(_surface) and _surface.is_visible_in_tree() and _current_source() == _source
		return
	if not _base_admitted() or _current_source() != _source: return
	var focus: Control = _return_focus.get_ref() as Control if _return_focus != null else null
	if is_instance_valid(focus) and not focus.is_queued_for_deletion() and focus.is_visible_in_tree() and focus.can_process() \
			and focus.get_focus_mode_with_override() != Control.FOCUS_NONE \
			and not (focus is BaseButton and focus.disabled) and not (focus is Slider and not focus.editable):
		focus.grab_focus()
		return
	var settings: Control = _surface._hosts.get(&"settings")
	if _return_host == &"settings" and _surface.entered_action == &"settings" \
			and is_instance_valid(settings) and settings.can_return_home():
		settings.focus_entry()
		return
	var backup: Control = _surface._hosts.get(&"backup")
	if _return_host != &"backup" or _surface.entered_action != &"backup" \
			or not is_instance_valid(backup) or not backup.can_return_home(): return
	backup.restore_quick_focus(_return_semantic)

func _publish(key: String, condition: Dictionary, source: Dictionary) -> void:
	if not is_instance_valid(edge): return
	condition.make_read_only()
	edge.publish_status(StringName(key), {"condition": condition, "source": source}, func() -> bool:
		return is_instance_valid(_port) and _base_admitted() and edge.matches_source(_current_source()) \
			and (condition.is_empty() or _port.is_quick_condition_current(condition)))

func _process(delta: float) -> void:
	if not is_instance_valid(edge): return
	if _focus_restore_pending and _foreground: _restore_focus()
	var source := _current_source()
	if source != _observed_source:
		_observed_source = source
		retain_contacts()
		if not edge.matches_source(source): edge.clear_status()
	var admitted := _admitted("save")
	if admitted != _was_admitted:
		_was_admitted = admitted
		retain_contacts()
	_pending_poll += delta
	if not _pending_token.is_empty():
		var stale := not _base_admitted() or source != _source
		if TIMING.periods(_pending_poll, TIMING.VALIDATION_INTERVAL) > 0:
			_pending_poll = TIMING.remainder(_pending_poll, TIMING.VALIDATION_INTERVAL)
			stale = stale or not _port.is_quick_condition_current(_condition)
		if stale:
			_cancel_pending()
			if is_instance_valid(_confirmation): _confirmation._finish(false)
	var presentation := {"locale": _surface._locale, "percent": _surface._percent, "font": _surface._font_style, "theme": _surface.theme}
	if presentation != _presentation:
		_presentation = presentation
		edge.set_presentation(presentation.locale, presentation.percent, presentation.font)
		edge.theme = _surface.theme
	edge.set_eligible(admitted)
	if source.is_empty() and not _surface.is_visible_in_tree() and TIMING.periods(_pending_poll, TIMING.VALIDATION_INTERVAL) > 0 \
			and _pending_token.is_empty() and not _focus_restore_pending:
		set_process(false)
