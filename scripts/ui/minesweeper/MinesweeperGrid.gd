extends Control

signal cell_action_requested(action: StringName, index: int, revision: int)
signal new_board_requested()
signal pan_requested(delta: Vector2)
signal zoom_step_requested(steps: int, anchor_local: Vector2, source: StringName)
signal pinch_zoom_requested(ratio: float, anchor_local: Vector2)
signal pinch_zoom_finished()
signal view_input_changed()
signal panning_changed(active: bool)
signal focused_cell_changed(index: int)
signal mode_changed(mode: StringName)

const LONG_PRESS_USEC := 500_000
const TOUCH_SLOP := 8.0
const MINESWEEPER_THEME := preload("res://scripts/ui/minesweeper/MinesweeperTheme.gd")
const CELL := preload("res://scripts/ui/minesweeper/MinesweeperCell.gd")
const TOP_KEYS := ["width","height","revision","mine_estimate","terminal","custody","cells"]
const TERMINAL_MARKS := ["mine","exploded","correct_flag","incorrect_flag"]
const MODES := [&"reveal",&"flag",&"drag"]
const TOGGLE_ACTION := &"game_toggle_board_mode"
const NEW_BOARD_ACTION := &"game_new_board"

var _scene_presentation := false
var cell_nodes: Array[Control] = []
var focused_index := -1
var mode: StringName = &"reveal"
var projection: Dictionary = {}
var _validated_frozen_projection: Dictionary = {}
var _locale := "en"
var _percent := 100
var _large := false
var _cell_theme: Theme
var _font_style := "pixel"
var _held_index := -1
var _held_revision := -1
var _held_action: StringName = &""
var _held_button := 0
var _hovered_index := -1
var _joy_direction: StringName = &""
var _confirm_held := false
var _mouse_dragging := false
var _mouse_drag_displacement := Vector2.ZERO
var _touch_id := -1
var _touch_index := -1
var _touch_revision := -1
var _long_press_at_usec := 0
var _touch_origin := Vector2.ZERO
var _touch_long_pressed := false
var _panning := false
var _right_stick_direction: StringName = &""
var _longpress_callback_active := false
var _interaction_blocked := false
var _input_owner: Object
var _action_cutoff := 0
var _toggle_contacts: Dictionary = {}
var _new_board_contacts: Dictionary = {}
var _foreground_input := true
var _touch_points: Dictionary = {}
var _pinch_start_distance := 0.0
var _pinch_active := false
var _touch_suppressed := false
var _trigger_states: Dictionary = {}
var _last_view_input_state := Vector2i(-1,-1)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_update_focus_mode()
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(cancel_input)
	mouse_exited.connect(_cancel_contacts)
	visibility_changed.connect(_on_view_visibility_changed)

static func accepts_input_owner(input_owner: Object) -> bool:
	if not is_instance_valid(input_owner): return false
	for method: String in ["get_contact_generation","get_held_contact_generation","has_held_contact_through","get_physical_contact_id","is_source_input_admitted"]:
		if not input_owner.has_method(method): return false
	for event: String in ["input_bindings_changed","source_input_custody_changed"]:
		if not input_owner.has_signal(event): return false
	return true

func configure_input(input_owner: Object) -> bool:
	if not accepts_input_owner(input_owner): return false
	if _input_owner != null: return _input_owner == input_owner
	_input_owner = input_owner
	_input_owner.connect("input_bindings_changed",_retain_action_contacts)
	_input_owner.connect("source_input_custody_changed",cancel_input)
	_retain_action_contacts()
	_refresh_view_input_state()
	return true

func _retain_action_contacts() -> void:
	if is_instance_valid(_input_owner):
		_action_cutoff = _input_owner.get_contact_generation()
		_toggle_contacts.clear()
		_new_board_contacts.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: _foreground_input = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: _foreground_input = true
	if what in [NOTIFICATION_DISABLED,NOTIFICATION_ENABLED,NOTIFICATION_PAUSED,NOTIFICATION_UNPAUSED,
			NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_IN]:
		cancel_input()

func _on_view_visibility_changed() -> void:
	if not is_visible_in_tree():
		cancel_input()
		return
	_retain_action_contacts()
	_refresh_view_input_state()

func configure(locale: String = "en", percent: int = 100, large: bool = false, palette: StringName = &"after_hours",
		high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel", day: int = 1) -> bool:
	return _configure_context(locale, percent, large, palette, high_contrast, colour_preset, font_style, day, false)

func configure_scene(locale: String = "en", percent: int = 100, large: bool = false, palette: StringName = &"after_hours", high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel") -> bool:
	return _configure_context(locale, percent, large, palette, high_contrast, colour_preset, font_style, null, true)

func _configure_context(locale: String = "en", percent: int = 100, large: bool = false, palette: StringName = &"after_hours", high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel", day: Variant = 1, scene: bool = false) -> bool:
	if _scene_presentation and not scene: return false
	var candidate: Theme = MINESWEEPER_THEME._build_context(locale, percent, palette, high_contrast, colour_preset, font_style, day, scene)
	if candidate == null: return false
	var content_changed: bool = _locale != locale.replace("_","-") or _percent != percent or _large != large or _font_style != font_style
	_locale = locale.replace("_","-")
	_percent = percent
	_large = large
	_font_style = font_style
	_scene_presentation = scene
	_cell_theme = candidate
	theme = candidate
	if content_changed: cancel_pointer_gesture()
	for cell: Control in cell_nodes: cell._apply_context(candidate, _locale, _large, scene)
	_reflow()
	_refresh_accessibility()
	return true

func can_present(value: Dictionary) -> bool:
	if is_same(value, _validated_frozen_projection): return not value.is_empty()
	var previous: Array = _validated_frozen_projection.get("cells", [])
	_validated_frozen_projection = {}
	if value.size() != TOP_KEYS.size() or not value.has_all(TOP_KEYS): return false
	if not value.width is int or value.width <= 0 or not value.height is int or value.height <= 0: return false
	if not value.revision is int or value.revision < 0 or (value.mine_estimate != null and not value.mine_estimate is int): return false
	if not value.terminal is bool or not value.custody is bool: return false
	var terminal_choices := 0
	if not value.cells is Array or value.cells.size() != value.width*value.height: return false
	var cells: Array = value.cells
	var custody: bool = value.custody
	var terminal: bool = value.terminal
	var frozen: bool = value.is_read_only() and cells.is_read_only()
	for index in cells.size():
		if not cells[index] is Dictionary: return false
		var public_cell: Dictionary = cells[index]
		if index >= previous.size() or previous[index] != public_cell:
			if not CELL.validate(public_cell) or public_cell.index != index: return false
		frozen = frozen and public_cell.is_read_only() and public_cell.actions.is_read_only()
		if custody and (public_cell.inspectable or not public_cell.actions.is_empty()): return false
		if terminal:
			var marked_choice: bool = not custody and public_cell.mark in ["marked_mine", "marked_flag"] \
				and public_cell.inspectable and public_cell.pressable and public_cell.actions == ["activate"] and not public_cell.bracketed
			if marked_choice: terminal_choices += 1
			elif public_cell.bracketed or public_cell.inspectable or public_cell.pressable or not public_cell.actions.is_empty(): return false
		elif public_cell.mark in TERMINAL_MARKS: return false
	if terminal_choices != int(terminal and not custody): return false
	if frozen: _validated_frozen_projection = value
	return true

func present(value: Dictionary) -> bool:
	if not can_present(value): return false
	var validated := _validated_frozen_projection
	_cancel_for_projection()
	projection = value
	_rebuild(validated)
	if projection.custody:
		_disarm_trigger_zoom()
		_retain_action_contacts()
		_confirm_held = false
		cancel_pointer_gesture()
	return true

func set_mode(next_mode: StringName) -> bool:
	if next_mode not in MODES: return false
	if next_mode == mode: return true
	cancel_pointer_gesture()
	mode = next_mode
	mode_changed.emit(mode)
	return true

func cancel_input() -> void:
	_disarm_trigger_zoom()
	_retain_action_contacts()
	cancel_pointer_gesture()
	_confirm_held = false
	_joy_direction = &""
	_right_stick_direction = &""
	if focused_index >= 0: _refresh_cell_contact(focused_index)
	_refresh_view_input_state()

func focus_cell(index: int) -> bool:
	if _interaction_blocked or projection.is_empty() or projection.custody or index < 0 or index >= cell_nodes.size(): return false
	if not projection.cells[index].inspectable: return false
	_set_focused(index)
	if is_inside_tree(): grab_focus()
	return true

func set_interaction_blocked(blocked: bool) -> void:
	if _interaction_blocked == blocked: return
	_interaction_blocked = blocked
	cancel_input()
	_update_focus_mode()
	if blocked: release_focus()

func _update_focus_mode() -> void:
	focus_mode = Control.FOCUS_ALL if not _interaction_blocked and not projection.is_empty() and not projection.custody and focused_index >= 0 else Control.FOCUS_NONE

func has_held_touch() -> bool:
	return _touch_id >= 0 or not _touch_points.is_empty()

func has_held_action() -> bool:
	return _held_index >= 0 or _mouse_dragging or has_held_touch() or _confirm_held

func _process(_delta: float) -> void:
	_process_trigger_zoom()
	if _touch_id >= 0: _update_long_press(Time.get_ticks_usec())

func _update_long_press(now_usec: int) -> void:
	if _interaction_blocked or _touch_id < 0 or _panning or _touch_long_pressed: return
	if now_usec < _long_press_at_usec or _touch_revision != projection.get("revision",-1): return
	var action: StringName = _pointer_action(_touch_index,MOUSE_BUTTON_RIGHT)
	_touch_long_pressed = true
	if _touch_index >= 0: _refresh_cell_contact(_touch_index)
	if action != &"":
		_longpress_callback_active = true
		cell_action_requested.emit(action,_touch_index,_touch_revision)
		_longpress_callback_active = false

func _rebuild(validated: Dictionary) -> void:
	if _cell_theme == null:
		_cell_theme = MINESWEEPER_THEME.build("en", 100, &"after_hours")
	var cells: Array = projection.cells
	var same_count: bool = cell_nodes.size() == cells.size()
	while cell_nodes.size() > cells.size():
		var removed: Control = cell_nodes.pop_back()
		remove_child(removed)
		removed.free()
	while cell_nodes.size() < cells.size():
		var cell: Control = CELL.new()
		add_child(cell)
		cell._apply_context(_cell_theme, _locale, _large, _scene_presentation)
		cell_nodes.append(cell)
	var frozen := is_same(projection, validated)
	for index in cells.size():
		var cell: CELL = cell_nodes[index]
		if frozen: cell._present_validated(cells[index])
		else: cell.present(cells[index])
	_reflow(same_count)
	var previous := focused_index
	focused_index = _repair_focus(previous)
	_update_focus_mode()
	_refresh_contacts(previous)
	if focused_index >= 0: focused_cell_changed.emit(focused_index)

func _reflow(reuse_layout: bool = false) -> void:
	if projection.is_empty(): return
	var target: int = 64 if _large else 48
	var required := Vector2(projection.width*target+4,projection.height*target+4)
	if reuse_layout and custom_minimum_size == required and size == required: return
	custom_minimum_size = required
	size = required
	for index in cell_nodes.size(): cell_nodes[index].position = Vector2(2+(index%projection.width)*target,2+(index/projection.width)*target)
	queue_redraw()

func _repair_focus(prior: int) -> int:
	if projection.custody: return -1
	for cell: Dictionary in projection.cells:
		if cell.bracketed and cell.inspectable: return cell.index
	if prior >= 0 and prior < projection.cells.size() and projection.cells[prior].inspectable: return prior
	for cell: Dictionary in projection.cells:
		if cell.inspectable: return cell.index
	return -1

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		handle_touch(event, Time.get_ticks_usec())
		return
	if _interaction_blocked or projection.is_empty() or projection.custody: return
	if event is InputEventMouseMotion:
		if event.device == -1: return
		if _mouse_dragging:
			_mouse_drag_displacement += event.relative
			if _panning or _mouse_drag_displacement.length() > 8.0:
				_set_panning(true)
				pan_requested.emit(event.relative)
			return
		var previous_hover := _hovered_index
		_hovered_index = _index_at(event.position)
		if _hovered_index != previous_hover:
			if previous_hover >= 0: cell_nodes[previous_hover].set_hovered(false)
			if _hovered_index >= 0: cell_nodes[_hovered_index].set_hovered(true)
		if _held_index >= 0 and _hovered_index != _held_index:
			_clear_hold()
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if event.device == -1: return
		var index: int = _index_at(event.position)
		if event.pressed:
			if has_held_touch(): return
			_clear_hold()
			if event.double_click or _confirm_held: return
			if mode == &"drag" and event.button_index == MOUSE_BUTTON_LEFT:
				_mouse_dragging = true
				_mouse_drag_displacement = Vector2.ZERO
				_refresh_view_input_state()
				return
			if index >= 0 and projection.cells[index].inspectable:
				_set_focused(index)
				grab_focus()
				_refresh_accessibility()
			var action: StringName = _pointer_action(index,event.button_index)
			if action == &"": return
			_held_index = index
			_held_revision = projection.revision
			_held_action = action
			_held_button = event.button_index
			_refresh_cell_contact(index)
			_refresh_view_input_state()
			cell_action_requested.emit(action,index,projection.revision)
		else:
			if _mouse_dragging and event.button_index == MOUSE_BUTTON_LEFT:
				_mouse_dragging = false
				_mouse_drag_displacement = Vector2.ZERO
				_set_panning(false)
				_refresh_view_input_state()
				return
			_clear_hold()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_LEFT,MOUSE_BUTTON_WHEEL_RIGHT]:
		if event.device == -1: return
		if event.ctrl_pressed:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] \
					and is_view_input_admitted() and not has_held_action():
				zoom_step_requested.emit(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1,event.position,&"wheel")
			accept_event()
			return
		if has_held_touch():
			accept_event()
			return
		cancel_pointer_gesture()
		var target: float = 64.0 if _large else 48.0
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: pan_requested.emit(Vector2(0,target))
			MOUSE_BUTTON_WHEEL_DOWN: pan_requested.emit(Vector2(0,-target))
			MOUSE_BUTTON_WHEEL_LEFT: pan_requested.emit(Vector2(target,0))
			MOUSE_BUTTON_WHEEL_RIGHT: pan_requested.emit(Vector2(-target,0))
		accept_event()
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_handle_navigation(event)

func _handle_navigation(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
		_observe_trigger_axis(event.device,event.axis,event.axis_value)
		accept_event()
		return
	if event is InputEventKey and event.pressed and event.echo: return
	if _handle_toggle(event): return
	if consume_new_board_input(event):
		new_board_requested.emit()
		accept_event()
		return
	var confirm_event: bool = (event is InputEventJoypadButton and event.is_action("ui_accept")) or (event is InputEventKey and event.keycode in [KEY_ENTER,KEY_KP_ENTER])
	if not event.is_pressed():
		if confirm_event:
			_confirm_held = false
			_refresh_view_input_state()
		_joy_direction = &""
		_right_stick_direction = &""
		return
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y]:
		if _held_index >= 0 or _mouse_dragging or has_held_touch() or _confirm_held: return
		var stick_direction: StringName = &"right" if event.axis == JOY_AXIS_RIGHT_X and event.axis_value > 0.5 else (&"left" if event.axis == JOY_AXIS_RIGHT_X and event.axis_value < -0.5 else (&"down" if event.axis_value > 0.5 else (&"up" if event.axis_value < -0.5 else &"")))
		if stick_direction == &"" or stick_direction == _right_stick_direction: return
		_right_stick_direction = stick_direction
		var target: float = 64.0 if _large else 48.0
		match stick_direction:
			&"right": pan_requested.emit(Vector2(-target,0))
			&"left": pan_requested.emit(Vector2(target,0))
			&"down": pan_requested.emit(Vector2(0,-target))
			&"up": pan_requested.emit(Vector2(0,target))
		return
	if _held_index >= 0 or _mouse_dragging or has_held_touch(): return
	var direction: StringName = &""
	for candidate: StringName in [&"ui_left",&"ui_right",&"ui_up",&"ui_down"]:
		if event.is_action_pressed(candidate): direction = candidate
	if event is InputEventJoypadMotion:
		if direction == &"" or direction == _joy_direction: return
		_joy_direction = direction
	var delta: Vector2i = Vector2i.ZERO
	match direction:
		&"ui_left": delta = Vector2i.LEFT
		&"ui_right": delta = Vector2i.RIGHT
		&"ui_up": delta = Vector2i.UP
		&"ui_down": delta = Vector2i.DOWN
	if delta != Vector2i.ZERO:
		_move_focus(delta)
		accept_event()
		return
	var confirm: bool = event is InputEventJoypadButton and event.is_action_pressed("ui_accept")
	if event is InputEventKey:
		confirm = event.keycode in [KEY_ENTER,KEY_KP_ENTER]
	if confirm:
		if _confirm_held: return
		_confirm_held = true
		_refresh_view_input_state()
		var action: StringName = _mode_action(focused_index)
		if action != &"": cell_action_requested.emit(action,focused_index,projection.revision)
		accept_event()

func _record_action_contact(seen: Dictionary, contact: String, generation: int) -> bool:
	var held_before: bool = _input_owner.has_held_contact_through(_action_cutoff)
	for id: String in seen.keys():
		if _input_owner.get_held_contact_generation(id) == seen[id]:
			held_before = true
		else:
			seen.erase(id)
	seen[contact] = generation
	return held_before

func _handle_toggle(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventJoypadButton) \
			or not InputMap.has_action(TOGGLE_ACTION) or not event.is_action_pressed(TOGGLE_ACTION,false,true): return false
	if not is_instance_valid(_input_owner): return true
	var contact: String = _input_owner.get_physical_contact_id(event)
	var generation: int = _input_owner.get_held_contact_generation(contact)
	if generation == 0: return true
	var held_before := _record_action_contact(_toggle_contacts, contact, generation)
	accept_event()
	if held_before or not _foreground_input or not has_focus() or not is_visible_in_tree() or not can_process() \
			or not _input_owner.is_source_input_admitted(): return true
	if _held_index >= 0 or _mouse_dragging or has_held_touch() or _confirm_held: return true
	set_mode(&"flag" if mode in [&"drag",&"reveal"] else &"reveal")
	return true

func consume_new_board_input(event: InputEvent, settled: bool = false) -> bool:
	if not (event is InputEventKey or event is InputEventJoypadButton) \
			or not InputMap.has_action(NEW_BOARD_ACTION) or not event.is_action_pressed(NEW_BOARD_ACTION,false,true): return false
	if event is InputEventKey and event.echo: return false
	if not is_instance_valid(_input_owner): return false
	if _input_owner.has_method("observe_physical_contact"):
		_input_owner.observe_physical_contact(event)
	var contact: String = _input_owner.get_physical_contact_id(event)
	var generation: int = _input_owner.get_held_contact_generation(contact)
	if generation == 0: return false
	var held_before := _record_action_contact(_new_board_contacts, contact, generation)
	if held_before or not _foreground_input or not is_visible_in_tree() or not can_process() \
			or not _input_owner.is_source_input_admitted(): return false
	if settled:
		if projection.is_empty() or not projection.terminal or not projection.custody: return false
	elif not has_focus() or _interaction_blocked or projection.is_empty() or projection.custody:
		return false
	if _held_index >= 0 or _mouse_dragging or has_held_touch() or _confirm_held: return false
	return true

func _move_focus(delta: Vector2i) -> void:
	if focused_index < 0: return
	var at: Vector2i = Vector2i(focused_index%projection.width,focused_index/projection.width)
	var target: Vector2i = at+delta
	if target.x < 0 or target.x >= projection.width or target.y < 0 or target.y >= projection.height:
		var neighbor_path := focus_neighbor_top if target.y < 0 else focus_neighbor_bottom
		if delta.x == 0 and not neighbor_path.is_empty():
			var neighbor := get_node_or_null(neighbor_path) as Control
			if neighbor != null and neighbor.is_visible_in_tree() and neighbor.focus_mode != Control.FOCUS_NONE:
				neighbor.grab_focus()
		return
	var index: int = target.y*projection.width+target.x
	if not projection.cells[index].inspectable: return
	_set_focused(index)

func handle_touch(event: InputEvent, now_usec: int, origin := Vector2.ZERO, zoom := Vector2.ONE) -> void:
	if _interaction_blocked or projection.is_empty() or projection.custody: return
	var point: Vector2 = (event.position - origin) / zoom
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.double_tap or _held_index >= 0 or _mouse_dragging or _confirm_held: return
			_touch_points[event.index] = get_global_transform_with_canvas()*point
			if _touch_suppressed: return
			if _touch_points.size() >= 2:
				_cancel_touch()
				if _touch_points.size() > 2:
					_finish_pinch()
					_touch_suppressed = true
					return
				if not is_view_input_admitted():
					_touch_suppressed = true
					return
				var points: Array = _touch_points.values()
				_pinch_start_distance = (points[0] as Vector2).distance_to(points[1])
				_pinch_active = _pinch_start_distance > 0.0
				if _pinch_active: _emit_pinch()
				else: _touch_suppressed = true
				return
			_touch_id = event.index
			_touch_origin = point
			_touch_index = _index_at(point)
			_touch_revision = projection.revision
			_long_press_at_usec = now_usec + LONG_PRESS_USEC
			_touch_long_pressed = false
			if _touch_index >= 0 and projection.cells[_touch_index].inspectable:
				_set_focused(_touch_index)
				grab_focus()
			if _touch_index >= 0: _refresh_cell_contact(_touch_index)
			_refresh_view_input_state()
		else:
			if not _touch_points.has(event.index): return
			_touch_points.erase(event.index)
			if _pinch_active or _touch_suppressed:
				_finish_pinch()
				_touch_suppressed = not _touch_points.is_empty()
				_refresh_view_input_state()
				return
			if event.index != _touch_id: return
			if event.canceled or _panning or point.distance_to(_touch_origin) > TOUCH_SLOP:
				_cancel_touch()
				return
			_update_long_press(now_usec)
			var admitted: bool = not _touch_long_pressed and _touch_revision == projection.revision and _index_at(point) == _touch_index
			var action: StringName = _mode_action(_touch_index) if admitted else &""
			var index: int = _touch_index
			var revision: int = _touch_revision
			_cancel_touch()
			if action != &"": cell_action_requested.emit(action,index,revision)
	elif event is InputEventScreenDrag:
		if not _touch_points.has(event.index): return
		_touch_points[event.index] = get_global_transform_with_canvas()*point
		if _pinch_active:
			_emit_pinch()
			return
		if _touch_suppressed or event.index != _touch_id: return
		var delta: Vector2 = event.relative / zoom
		if not _panning and point.distance_to(_touch_origin) <= TOUCH_SLOP:
			_update_long_press(now_usec)
			return
		if not _panning:
			_set_panning(true)
			if _touch_index >= 0: _refresh_cell_contact(_touch_index)
		pan_requested.emit(delta)

func _emit_pinch() -> void:
	var points: Array = _touch_points.values()
	var midpoint: Vector2 = (points[0]+points[1])*0.5
	var distance: float = (points[0] as Vector2).distance_to(points[1])
	pinch_zoom_requested.emit(distance/_pinch_start_distance,get_global_transform_with_canvas().affine_inverse()*midpoint)

func _finish_pinch() -> void:
	if not _pinch_active: return
	_pinch_active = false
	_pinch_start_distance = 0.0
	pinch_zoom_finished.emit()

func is_view_input_admitted() -> bool:
	return _foreground_input and not _interaction_blocked and not projection.is_empty() and not projection.custody \
		and is_visible_in_tree() and can_process() \
		and (not is_instance_valid(_input_owner) or _input_owner.is_source_input_admitted())

func _refresh_view_input_state() -> void:
	var state := Vector2i(int(has_held_action()),int(is_view_input_admitted()))
	if state == _last_view_input_state: return
	_last_view_input_state = state
	view_input_changed.emit()

func _disarm_trigger_zoom() -> void:
	for device: int in _trigger_states:
		_trigger_states[device].neutral = Vector2i.ZERO
		_trigger_states[device].pressed = Vector2i.ONE
		_trigger_states[device].pending = 0

func _observe_trigger_axis(device: int, axis: int, value: float) -> void:
	if not _trigger_states.has(device):
		_trigger_states[device] = {"values":Vector2.ZERO,"neutral":Vector2i.ZERO,"pressed":Vector2i.ONE,"pending":0}
	var state: Dictionary = _trigger_states[device]
	var side := 0 if axis == JOY_AXIS_TRIGGER_LEFT else 1
	state.values[side] = value
	if value <= 0.2 or is_equal_approx(value,0.2):
		state.neutral[side] = 1
		state.pressed[side] = 0
	elif value >= 0.5:
		if state.pressed[side] == 0 and state.neutral == Vector2i.ONE:
			state.pending |= 1 << side
		state.pressed[side] = 1

func _poll_trigger_axes() -> void:
	for device: int in Input.get_connected_joypads():
		_observe_trigger_axis(device,JOY_AXIS_TRIGGER_LEFT,Input.get_joy_axis(device,JOY_AXIS_TRIGGER_LEFT))
		_observe_trigger_axis(device,JOY_AXIS_TRIGGER_RIGHT,Input.get_joy_axis(device,JOY_AXIS_TRIGGER_RIGHT))

func _process_trigger_zoom() -> void:
	if not is_view_input_admitted() or not has_focus():
		_disarm_trigger_zoom()
		return
	_poll_trigger_axes()
	for device: int in _trigger_states:
		var state: Dictionary = _trigger_states[device]
		var pending: int = state.pending
		state.pending = 0
		if has_held_action() or pending == 0 or pending == 3: continue
		if state.values.x >= 0.5 and state.values.y >= 0.5: continue
		zoom_step_requested.emit(-1 if pending == 1 else 1,Vector2(-1,-1),&"controller")

func _pointer_action(index: int, button: int) -> StringName:
	if index < 0: return &""
	var actions: Array = projection.cells[index].actions
	if button == MOUSE_BUTTON_RIGHT:
		if "unflag" in actions: return &"unflag"
		if "flag" in actions: return &"flag"
		return &""
	return _mode_action(index)

func _mode_action(index: int) -> StringName:
	if index < 0 or projection.is_empty() or index >= projection.get("cells", []).size(): return &""
	var actions: Array = projection.cells[index].actions
	if "activate" in actions: return &"activate"
	if mode == &"drag": return &""
	if "chord" in actions: return &"chord"
	if mode == &"reveal":
		if "reveal" in actions: return &"reveal"
	elif mode == &"flag":
		if "unflag" in actions: return &"unflag"
		if "flag" in actions: return &"flag"
	return &""

func _index_at(point: Vector2) -> int:
	var target: int = 64 if _large else 48
	var local_point: Vector2 = point-Vector2(2,2)
	if local_point.x < 0 or local_point.y < 0: return -1
	var column: int = int(local_point.x/target)
	var row: int = int(local_point.y/target)
	if column >= projection.width or row >= projection.height: return -1
	return row*projection.width+column

func _clear_hold() -> void:
	var previous := _held_index
	_held_index = -1
	_held_revision = -1
	_held_action = &""
	_held_button = 0
	if previous >= 0: _refresh_cell_contact(previous)
	_refresh_accessibility()
	_refresh_view_input_state()

func _cancel_contacts() -> void:
	if _hovered_index >= 0: cell_nodes[_hovered_index].set_hovered(false)
	_hovered_index = -1
	_clear_hold()

func _cancel_touch() -> void:
	var previous := _touch_index
	_touch_id = -1
	_touch_index = -1
	_touch_revision = -1
	_touch_long_pressed = false
	_set_panning(false)
	if previous >= 0 and previous < cell_nodes.size(): _refresh_cell_contact(previous)
	_refresh_view_input_state()

func cancel_pointer_gesture() -> void:
	_finish_pinch()
	_touch_points.clear()
	_touch_suppressed = false
	_cancel_contacts()
	_mouse_dragging = false
	_mouse_drag_displacement = Vector2.ZERO
	_cancel_touch()

func _cancel_for_projection() -> void:
	if not _longpress_callback_active:
		cancel_pointer_gesture()
		return
	_touch_index = -1
	_cancel_contacts()
	_mouse_dragging = false
	_mouse_drag_displacement = Vector2.ZERO
	_set_panning(false)

func _set_panning(active: bool) -> void:
	if _panning == active: return
	_panning = active
	panning_changed.emit(active)

func _set_focused(index: int) -> void:
	if focused_index == index: return
	var previous := focused_index
	focused_index = index
	_refresh_contacts(previous)
	focused_cell_changed.emit(index)

func _on_focus_entered() -> void:
	_disarm_trigger_zoom()
	_retain_action_contacts()
	if focused_index >= 0: _refresh_cell_contact(focused_index)
	_refresh_view_input_state()
	if focused_index >= 0: focused_cell_changed.emit(focused_index)

func _refresh_cell_contact(index: int) -> void:
	var touch_pressed: bool = (index == _touch_index and _touch_revision == projection.get("revision", -1)
		and not _panning and not _touch_long_pressed
		and _mode_action(index) != &"")
	cell_nodes[index].set_contact(index == focused_index and has_focus(),
		index == _hovered_index, index == _held_index or touch_pressed)

func _refresh_contacts(previous: int = -1) -> void:
	if previous >= 0 and previous < cell_nodes.size() and previous != focused_index:
		_refresh_cell_contact(previous)
	if focused_index >= 0: _refresh_cell_contact(focused_index)
	_refresh_accessibility()
	_refresh_view_input_state()

func _refresh_accessibility() -> void:
	if projection.is_empty() or focused_index < 0:
		accessibility_name = ""
		return
	var row: int = focused_index/projection.width+1
	var column: int = focused_index%projection.width+1
	var visible: String = cell_nodes[focused_index].accessibility_name
	if visible.is_empty():
		var covered: bool = projection.cells[focused_index].face == "covered"
		match _locale:
			"zh-CN": visible = "未揭开" if covered else "空白"
			"zh-HK": visible = "未揭開" if covered else "空白"
			"ja": visible = "未開封" if covered else "空白"
			"ko": visible = "닫힌 칸" if covered else "빈칸"
			_: visible = "Covered" if covered else "Blank"
	match _locale:
		"zh-CN": accessibility_name = "第%d行，第%d列，%s" % [row,column,visible]
		"zh-HK": accessibility_name = "第%d行，第%d欄，%s" % [row,column,visible]
		"ja": accessibility_name = "%d行、%d列、%s" % [row,column,visible]
		"ko": accessibility_name = "%d행, %d열, %s" % [row,column,visible]
		_: accessibility_name = "Row %d, column %d, %s" % [row,column,visible]

func _draw() -> void:
	if projection.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO,size),get_theme_color(&"controlled_face",&"Minesweeper"))
	draw_rect(Rect2(Vector2.ZERO,size),get_theme_color(&"dark_registration",&"Minesweeper"),false,2)
