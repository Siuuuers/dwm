extends GutTest

const MENU := preload("res://scenes/menu/MenuScene.tscn")

class Locale extends Node:
	signal locale_changed(locale: String)
	func get_locale() -> String: return "en"
	func has_key(_key: String) -> bool: return true
	func t(key: String, _parameters: Dictionary = {}) -> String: return key

class Profile extends Node:
	signal preference_changed(path: StringName, value: Variant)
	func get_preference(_path: StringName, fallback: Variant = null) -> Variant: return fallback

class DeferredSettings extends Control:
	signal departure_resolved()
	signal window_hidden()
	var settings_content: Control
	var departing := false
	func _ready() -> void:
		settings_content = Control.new()
		add_child(settings_content)
		var rail := Button.new()
		rail.name = "LanguageCategory"
		settings_content.add_child(rail)
	func can_return_home() -> bool: return true
	func hide_window() -> void:
		departing = true
		await departure_resolved
		hide()
		window_hidden.emit()

class NewAccOwner extends RefCounted:
	var requires_confirmation := true
	var live := false
	var prepares := 0
	var commits := 0
	var retries: Array[String] = []
	var cancels: Array[String] = []
	var on_commit: Callable
	func prepare_new_run_action() -> Dictionary:
		prepares += 1
		return {"ok": true, "value": {"token": "prepared-lifetime", "requires_confirmation": requires_confirmation,
			"replaces_autosave": true, "replaces_live": live}}
	func commit_prepared_new_run(_token: String) -> Dictionary:
		commits += 1
		if on_commit.is_valid(): on_commit.call()
		return {"ok": false, "recovery_required": true, "transaction_id": "retained-lifetime"}
	func cancel_prepared_new_run(token: String) -> Dictionary:
		cancels.append(token)
		return {"ok": true}
	func retry_new_run(transaction: String) -> Dictionary:
		retries.append(transaction)
		return {"ok": true}

var original_scene: Node
var source: Control
var destination: Control
var destination_button: Button
var menu: Control
var save_owner: NewAccOwner
var settings: DeferredSettings

func before_each() -> void:
	var loader := get_node("/root/StartupLoader")
	loader.queue_resources(["res://scenes/narrative/SceneHost.tscn"])
	while not loader.resources_ready(["res://scenes/narrative/SceneHost.tscn"]):
		await get_tree().process_frame
	original_scene = get_tree().current_scene
	source = Control.new()
	source.size = Vector2(1280, 720)
	get_tree().root.add_child(source)
	get_tree().current_scene = source
	var locale := Locale.new()
	var profile := Profile.new()
	source.add_child(locale)
	source.add_child(profile)
	save_owner = NewAccOwner.new()
	menu = MENU.instantiate()
	preload("res://tests/support/TitleSettingsServices.gd").configure(menu, {"profile": profile, "localization": locale})
	menu.configure_new_acc_owner(save_owner)
	source.add_child(menu)
	for frame in 3: await get_tree().process_frame

func after_each() -> void:
	get_node("/root/StartupLoader").set_process(true)
	get_tree().current_scene = original_scene if is_instance_valid(original_scene) else null
	if is_instance_valid(source): source.free()
	if is_instance_valid(destination): destination.free()
	await get_tree().process_frame

func after_all() -> void:
	var loader := get_node("/root/StartupLoader")
	while not loader._active.is_empty() or not loader._pending.is_empty():
		await get_tree().process_frame

func _install_deferred_settings() -> void:
	settings = DeferredSettings.new()
	menu._setting_host.add_child(settings)
	menu._setting_instance = settings
	settings.window_hidden.connect(menu._setting_closed)
	menu._setting_host.show()
	menu._update_title_destination()

func _show_destination(change_scene: bool) -> void:
	destination = Control.new()
	destination.size = Vector2(1280, 720)
	get_tree().root.add_child(destination)
	destination_button = Button.new()
	destination_button.text = "Destination action"
	destination_button.size = Vector2(240, 64)
	destination.add_child(destination_button)
	if change_scene: get_tree().current_scene = destination
	destination_button.grab_focus()

func _assert_no_outgoing_preparation() -> void:
	assert_eq(save_owner.prepares, 0, "Retired title cannot prepare New Acc")
	assert_eq(save_owner.commits, 0, "Retired title cannot commit New Acc")
	assert_false(is_instance_valid(menu._confirmation), "Retired title cannot mount a consent sheet")
	assert_eq(get_tree().root.gui_get_focus_owner(), destination_button, "Destination keeps native focus")

func test_scene_replacement_during_settings_departure_cannot_prepare_from_still_live_title() -> void:
	_install_deferred_settings()
	menu._new_acc_button.pressed.emit()
	assert_true(settings.departing, "Real Menu waits for Settings departure")
	assert_eq(save_owner.prepares, 0)
	_show_destination(true)
	assert_true(source.is_inside_tree(), "Source intentionally remains alive to isolate scene identity")
	settings.departure_resolved.emit()
	_assert_no_outgoing_preparation()
	await get_tree().process_frame
	assert_eq(get_tree().root.gui_get_focus_owner(), destination_button)

func test_queued_source_ancestor_during_departure_cannot_prepare_before_frame_end() -> void:
	_install_deferred_settings()
	menu._new_acc_button.pressed.emit()
	assert_true(settings.departing)
	_show_destination(false)
	source.queue_free()
	assert_true(menu.is_inside_tree(), "Queued ancestor has not left the tree yet")
	assert_false(menu.is_queued_for_deletion(), "Checking only Menu itself would miss retirement")
	settings.departure_resolved.emit()
	_assert_no_outgoing_preparation()
	await get_tree().process_frame
	assert_false(is_instance_valid(source))
	assert_eq(get_tree().root.gui_get_focus_owner(), destination_button)

func test_synchronous_commit_retiring_title_cannot_mount_post_return_recovery() -> void:
	await menu._on_new_acc_pressed()
	assert_eq(save_owner.prepares, 1)
	assert_true(is_instance_valid(menu._confirmation))
	save_owner.on_commit = func():
		_show_destination(true)
		source.queue_free()
	var sheet: Control = menu._confirmation
	sheet.confirm_button.pressed.emit()
	for frame in 3: await get_tree().process_frame
	assert_eq(save_owner.commits, 1)
	assert_true(not is_instance_valid(menu) or not is_instance_valid(menu._confirmation), "No recovery sheet may appear on retired title")
	assert_eq(get_tree().root.gui_get_focus_owner(), destination_button)
	await get_tree().process_frame
	assert_false(is_instance_valid(source))
	assert_eq(get_tree().root.gui_get_focus_owner(), destination_button)

func test_synchronous_commit_detaches_source_before_return_without_new_root_lookup() -> void:
	await menu._on_new_acc_pressed()
	assert_eq(save_owner.prepares, 1)
	save_owner.on_commit = func():
		_show_destination(true)
		source.get_parent().remove_child(source)
	var sheet: Control = menu._confirmation
	sheet.confirm_button.pressed.emit()
	for frame in 3: await get_tree().process_frame
	assert_eq(save_owner.commits, 1)
	assert_false(source.is_inside_tree())
	assert_false(is_instance_valid(menu._confirmation), "Detached Menu cannot mount recovery")
	assert_eq(get_tree().root.gui_get_focus_owner(), destination_button)
	assert_false(save_owner.cancels.is_empty(), "Retained owner receives transient cleanup")


func test_replacement_opens_consent_without_busy_frame_wait() -> void:
	menu._new_acc_button.pressed.emit()
	assert_eq(save_owner.prepares, 1)
	assert_true(is_instance_valid(menu._confirmation))
	assert_false(menu._title_welcome.status.visible)
	assert_eq(menu._confirmation.request.body, "Your autosave and manual saves will stay intact. Start from the beginning?")
	assert_eq(save_owner.commits, 0)

func test_unsaved_progress_warning_takes_precedence_over_autosave() -> void:
	save_owner.live = true
	menu._new_acc_button.pressed.emit()
	assert_eq(menu._confirmation.request.body, "Starting over discards unsaved progress. Your existing saves stay intact.")
	assert_eq(save_owner.commits, 0, "Replacement still needs consent")

func test_fresh_start_presents_busy_once_and_ignores_duplicate_press() -> void:
	save_owner.requires_confirmation = false
	var drawn := [false]
	var observe_draw := func():
		if is_instance_valid(menu) and menu._title_welcome.status.visible:
			drawn[0] = menu._title_welcome.status.text.begins_with("Starting the story")
	RenderingServer.frame_post_draw.connect(observe_draw)
	save_owner.on_commit = func():
		if DisplayServer.get_name() != "headless":
			assert_true(drawn[0], "Busy feedback was drawn before commit")
	menu._new_acc_button.pressed.emit()
	assert_eq(save_owner.prepares, 1)
	assert_eq(save_owner.commits, 0)
	assert_eq(menu._title_welcome.status.text, "Starting the story.")
	assert_eq(menu._new_acc_button.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(menu._new_acc_button.focus_mode, Control.FOCUS_NONE)
	menu._new_acc_button.pressed.emit()
	for frame in 3: await get_tree().process_frame
	assert_eq(save_owner.prepares, 1)
	assert_eq(save_owner.commits, 1)
	RenderingServer.frame_post_draw.disconnect(observe_draw)
	menu._confirmation.confirm_button.pressed.emit()
	for frame in 3: await get_tree().process_frame
	assert_eq(save_owner.retries, ["retained-lifetime"])
	assert_eq(save_owner.commits, 1)
	assert_eq(menu._new_acc_transaction, "")


func test_scene_change_during_busy_commit_cancels_preparation_without_starting() -> void:
	await menu._on_new_acc_pressed()
	menu._confirmation.confirm_button.pressed.emit()
	assert_eq(save_owner.commits, 0)
	assert_eq(menu._title_welcome.status.text, "Starting the story.")
	_show_destination(true)
	for frame in 3: await get_tree().process_frame
	assert_eq(save_owner.commits, 0, "retired title cannot commit after the rendered busy frame")
	assert_has(save_owner.cancels, "prepared-lifetime")
	assert_eq(get_tree().root.gui_get_focus_owner(), destination_button)


func _pause_destination_loading() -> void:
	var loader := get_node("/root/StartupLoader")
	loader.set_process(false)
	for path: String in menu.TITLE_DESTINATIONS.new_acc:
		loader._loaded.erase(path)

func test_early_click_waits_with_loading_and_dispatches_once() -> void:
	_pause_destination_loading()
	menu._new_acc_button.pressed.emit()
	assert_eq(menu._pending_destination, "new_acc")
	assert_eq(menu._title_welcome.status.text, "Loading.")
	assert_true(menu._title_welcome.status.visible)
	assert_eq(save_owner.prepares, 0)
	menu._new_acc_button.pressed.emit()
	menu._gallery_button.pressed.emit()
	assert_eq(menu._pending_destination, "new_acc", "First accepted click owns the pending intent")
	get_node("/root/StartupLoader").set_process(true)
	await wait_until(func(): return menu._pending_destination == "", 10.0)
	assert_eq(menu._pending_destination, "")
	assert_eq(save_owner.prepares, 1, "Loaded destination dispatches its original handler once")
	assert_true(is_instance_valid(menu._confirmation))

func test_early_cancel_resumes_other_title_destinations() -> void:
	var loader := get_node("/root/StartupLoader")
	var gallery: String = menu.TITLE_DESTINATIONS.gallery[0]
	await wait_until(func(): return loader.resources_ready([gallery]), 10.0)
	loader._loaded.erase(gallery)
	_pause_destination_loading()
	menu._new_acc_button.pressed.emit()
	menu._start_title_resource_loading()
	assert_false(gallery in loader._pending, "Delayed prefetch cannot undo the pending New Account request")
	loader.set_process(true)
	await wait_until(func(): return is_instance_valid(menu._confirmation), 10.0)
	assert_not_null(menu._confirmation)
	if not is_instance_valid(menu._confirmation): return
	menu._confirmation.cancel_button.pressed.emit()
	assert_eq(save_owner.cancels, ["prepared-lifetime"])
	assert_eq(save_owner.commits, 0)
	assert_true(menu._new_acc_button.has_focus())
	var paths: Array = menu.TITLE_DESTINATIONS.gallery
	await wait_until(func(): return get_node("/root/StartupLoader").resources_ready(paths), 10.0)
	assert_true(get_node("/root/StartupLoader").resources_ready(paths))

func test_scene_change_during_destination_loading_drops_pending_action() -> void:
	_pause_destination_loading()
	menu._new_acc_button.pressed.emit()
	_show_destination(true)
	await get_tree().process_frame
	assert_eq(menu._pending_destination, "")
	get_node("/root/StartupLoader").set_process(true)
	for frame in 4: await get_tree().process_frame
	_assert_no_outgoing_preparation()

func test_menu_exit_during_destination_loading_drops_pending_action() -> void:
	_pause_destination_loading()
	menu._new_acc_button.pressed.emit()
	_show_destination(true)
	source.get_parent().remove_child(source)
	assert_eq(menu._pending_destination, "")
	get_node("/root/StartupLoader").set_process(true)
	for frame in 4: await get_tree().process_frame
	_assert_no_outgoing_preparation()

func test_loading_waits_for_existing_settings_departure() -> void:
	_pause_destination_loading()
	_install_deferred_settings()
	menu._new_acc_button.pressed.emit()
	assert_true(settings.departing)
	assert_true(settings.visible, "Existing Settings departure retains ownership until resolved")
	assert_false(menu._title_welcome.visible)
	settings.departure_resolved.emit()
	assert_false(settings.visible)
	assert_true(menu._title_welcome.visible)
	assert_eq(menu._title_welcome.status.text, "Loading.")
	get_node("/root/StartupLoader").set_process(true)
	for frame in 10: await get_tree().process_frame
	assert_eq(save_owner.prepares, 1)
