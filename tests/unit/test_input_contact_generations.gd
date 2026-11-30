extends GutTest

const INPUT := preload("res://autoload/InputManager.gd")
const PROFILE := preload("res://autoload/ProfileManager.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")
const HANDLE := {"generation": 1, "handle_id": "input-contact-test", "holder": &"canonical-pause", "reason": &"universal_pause"}
var _map_backup: Dictionary = {}

func before_each() -> void:
	for action: StringName in InputMap.get_actions():
		_map_backup[action] = {"deadzone": InputMap.action_get_deadzone(action),
			"events": InputMap.action_get_events(action).duplicate(true)}

func after_each() -> void:
	for action: StringName in InputMap.get_actions():
		if not _map_backup.has(action): InputMap.erase_action(action)
	for action: StringName in _map_backup:
		if not InputMap.has_action(action): InputMap.add_action(action)
		InputMap.action_set_deadzone(action, _map_backup[action].deadzone)
		InputMap.action_erase_events(action)
		for event: InputEvent in _map_backup[action].events: InputMap.action_add_event(action, event)
	_map_backup.clear()

func _manager() -> Node:
	var manager := INPUT.new()
	add_child_autofree(manager)
	return manager

func _key(code: int, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	event.echo = echo
	return event

func _joy(device: int, pressed: bool = true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = JOY_BUTTON_X
	event.pressed = pressed
	return event

func test_cutoff_only_blocks_contacts_held_when_it_was_taken() -> void:
	var manager := _manager()
	manager._input(_key(KEY_F))
	manager._input(_key(KEY_G))
	var cutoff: int = manager.get_contact_generation()
	manager._input(_key(KEY_F, false))
	manager._input(_key(KEY_F))
	assert_true(manager.has_held_contact_through(cutoff), "G remains held")
	manager._input(_key(KEY_G, false))
	assert_false(manager.has_held_contact_through(cutoff), "repressed F has a fresh generation")
	assert_eq(manager.get_held_contact_count(), 1)

func test_duplicate_press_echo_and_release_require_a_new_physical_generation() -> void:
	var manager := _manager()
	var event := _key(KEY_F)
	var id: String = manager.get_physical_contact_id(event)
	manager._input(event)
	var first: int = manager.get_held_contact_generation(id)
	manager._input(_key(KEY_F))
	manager._input(_key(KEY_F, true, true))
	assert_eq(manager.get_held_contact_generation(id), first)
	manager._input(_key(KEY_F, false))
	assert_eq(manager.get_held_contact_count(), 0)
	manager._input(_key(KEY_F, true, true))
	assert_eq(manager.get_held_contact_count(), 0, "orphan echo cannot manufacture a fresh contact")
	manager._input(_key(KEY_F))
	assert_gt(manager.get_held_contact_generation(id), first)

func test_emulation_and_impulses_never_create_or_release_physical_contacts() -> void:
	var manager := _manager()
	var event := _key(KEY_F)
	manager._input(event)
	var held_id: String = manager.get_physical_contact_id(event)
	var before: int = manager.get_held_contact_generation(held_id)
	var emulated := _key(KEY_F, false)
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	assert_eq(manager.get_physical_contact_id(emulated), "")
	manager._input(emulated)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	assert_eq(manager.get_physical_contact_id(wheel), "")
	manager._input(wheel)
	assert_eq(manager.get_physical_contact_id(InputEventMouseMotion.new()), "")
	assert_eq(manager.get_physical_contact_id(InputEventJoypadMotion.new()), "")
	assert_eq(manager.get_physical_contact_id(null), "")
	assert_eq(manager.get_held_contact_generation(held_id), before)

func test_contact_types_and_devices_remain_distinct_and_generations_are_global() -> void:
	var manager := _manager()
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.pressed = true
	var action := InputEventAction.new()
	action.action = &"game_toggle_board_mode"
	action.pressed = true
	var events: Array[InputEvent] = [_key(KEY_F), mouse, touch, _joy(1), _joy(10), action]
	var previous := 0
	for event: InputEvent in events:
		manager._input(event)
		var id: String = manager.get_physical_contact_id(event)
		var generation: int = manager.get_held_contact_generation(id)
		assert_gt(generation, previous)
		previous = generation
	assert_eq(manager.get_held_contact_count(), events.size())
	manager._input(_joy(1, false))
	assert_eq(manager.get_held_contact_generation("joy:1:%s" % JOY_BUTTON_X), 0)
	assert_gt(manager.get_held_contact_generation("joy:10:%s" % JOY_BUTTON_X), 0)

func test_disconnect_cleans_only_that_device_before_notification_and_reconnect_is_fresh() -> void:
	var manager := _manager()
	manager._input(_joy(1))
	manager._input(_joy(10))
	manager._input(_key(KEY_F))
	var id: String = manager.get_physical_contact_id(_joy(1))
	var first: int = manager.get_held_contact_generation(id)
	assert_true(manager.begin_suspend(HANDLE).ok)
	assert_true(manager.resume(HANDLE).ok)
	var observed: Array = []
	manager.controller_disconnected.connect(func(device): observed.append([device, manager.get_held_contact_generation(id), manager._held_at_resume, manager.get_held_contact_generation("joy:10:%s" % JOY_BUTTON_X)]))
	manager._on_joy_connection_changed(1, false)
	assert_eq(observed.size(), 1)
	assert_eq(observed[0][1], 0)
	assert_eq(observed[0][2], 2)
	assert_gt(observed[0][3], 0)
	assert_false(manager.is_source_input_admitted())
	manager._on_joy_connection_changed(1, true)
	assert_eq(manager.get_held_contact_generation(id), 0, "reconnect itself is not a press")
	manager._input(_joy(1))
	assert_gt(manager.get_held_contact_generation(id), first)

func test_pause_release_quarantine_retains_generations_and_disconnect_can_finish_neutrality() -> void:
	var manager := _manager()
	manager._input(_joy(2))
	var held_id: String = manager.get_physical_contact_id(_joy(2))
	var before: int = manager.get_held_contact_generation(held_id)
	assert_true(manager.begin_suspend(HANDLE).ok)
	assert_false(manager.is_source_input_admitted())
	manager._input(_joy(2))
	assert_eq(manager.get_held_contact_generation(held_id), before)
	assert_true(manager.resume(HANDLE).ok)
	assert_eq(manager._held_at_resume, 1)
	manager._input(_key(KEY_F))
	await get_tree().process_frame
	assert_false(manager.is_source_input_admitted())
	manager._on_joy_connection_changed(2, false)
	assert_gt(manager.get_held_contact_generation(manager.get_physical_contact_id(_key(KEY_F))), 0)
	assert_true(manager.is_source_input_admitted(), "a new press after resume cannot prolong quarantine")

func test_real_controls_rebind_publication_retains_the_same_held_physical_generation() -> void:
	var profile := PROFILE.new()
	add_child_autofree(profile)
	assert_true(profile.initialize(STORAGE.new("input-contact.memory", FILES.new())).ok)
	var manager := _manager()
	assert_true(manager.initialize(profile).ok)
	manager._input(_key(KEY_F))
	var held_id: String = manager.get_physical_contact_id(_key(KEY_F))
	var before: int = manager.get_held_contact_generation(held_id)
	var generations: Array = []
	manager.input_bindings_changed.connect(func(): generations.append(manager.get_held_contact_generation(held_id)))
	var binding := _key(KEY_F6)
	binding.keycode = 0 # Canonical physical binding record; native packets below carry both codes.
	var rebound: Dictionary = manager.rebind_action("game_toggle_board_mode", binding)
	assert_true(rebound.ok, str(rebound))
	if not rebound.ok: return
	assert_eq(generations, [before])
	assert_eq(manager.get_held_contact_generation(held_id), before)
	assert_true(_key(KEY_F6).is_action_pressed(&"game_toggle_board_mode"))
	assert_false(_key(KEY_F).is_action_pressed(&"game_toggle_board_mode"))
	manager._input(_key(KEY_F, false))
	assert_eq(manager.get_held_contact_count(), 0)
	manager._input(_key(KEY_F6))
	var id: String = manager.get_physical_contact_id(_key(KEY_F6))
	assert_gt(manager.get_held_contact_generation(id), before)

func test_forwarded_and_parent_packets_share_one_generation_and_one_release() -> void:
	var manager := _manager()
	var press := _key(KEY_F)
	var id: String = manager.get_physical_contact_id(press)
	manager.observe_physical_contact(press)
	var first: int = manager.get_held_contact_generation(id)
	manager._input(press)
	manager.observe_physical_contact(press.duplicate())
	assert_eq(manager.get_held_contact_generation(id), first)
	manager.observe_physical_contact(_key(KEY_F, false))
	manager._input(_key(KEY_F, false))
	manager.observe_physical_contact(null)
	assert_eq(manager.get_held_contact_count(), 0)
	manager._input(_key(KEY_F))
	assert_gt(manager.get_held_contact_generation(id), first)
