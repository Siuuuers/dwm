extends GutTest
## Host palette and readiness contracts use an explicit configuration owner.
const DESKTOP := preload("res://scenes/desktop/ComputerDesktop.tscn")
const GAME_STATE := preload("res://autoload/GameState.gd")

class IsolatedDesktop extends ComputerDesktop:
	func _configure_from_bootstrap() -> void: pass
class ConfigurationFixture extends RefCounted:
	var answer: Dictionary = {"ok":true,"value":{"dark_mode":true}}
	func get_run_configuration() -> Dictionary: return answer.duplicate(true)

func _settle() -> void:
	for frame in 6: await get_tree().process_frame

func test_malformed_unavailable_replacement_and_changed_capture_are_refused_atomically() -> void:
	var desktop: Control = DESKTOP.instantiate()
	desktop.set_script(IsolatedDesktop)
	add_child_autofree(desktop)
	var placeholder := GAME_STATE.new()
	autofree(placeholder)
	placeholder.reset_game()
	assert_false(desktop.configure_run_configuration(placeholder).ok)
	var owner := ConfigurationFixture.new()
	owner.answer.value.dark_mode = 1
	assert_false(desktop.configure_run_configuration(owner).ok)
	assert_false(desktop._run_configuration_ready)
	owner.answer.value.dark_mode = true
	assert_true(desktop.configure_run_configuration(owner).ok)
	var current: Theme = desktop.theme
	assert_false(desktop.configure_run_configuration(ConfigurationFixture.new()).ok)
	owner.answer.value.dark_mode = false
	assert_false(desktop.configure_run_configuration(owner).ok)
	assert_same(desktop.theme,current)
	assert_eq(desktop._run_palette,&"midnight")


class StartupFixture extends Node:
	signal application_ready()
	var available := false
	var runtime_ready: bool:
		get: return available

class InertQuickFixture extends Node:
	func observe_input(_event: InputEvent) -> bool: return false
	func handle_input(_event: InputEvent) -> bool: return false

class EarlyDesktop extends ComputerDesktop:
	var startup: Node
	func _configure_from_bootstrap() -> void:
		_bootstrap = startup
		super._configure_from_bootstrap()

func test_early_production_bootstrap_path_stays_hidden_until_captured_palette_is_admitted() -> void:
	var startup := StartupFixture.new()
	add_child_autofree(startup)
	var desktop: Control = DESKTOP.instantiate()
	desktop.set_script(EarlyDesktop)
	desktop.startup = startup
	assert_true(desktop.configure_run_configuration(ConfigurationFixture.new()).ok)
	# This test isolates only unrelated Backup/Quick initialization while running
	# the production readiness/captured-owner/masking method itself.
	desktop._backup_port = RefCounted.new()
	var quick := InertQuickFixture.new()
	add_child_autofree(quick)
	desktop._quick_commands = quick
	startup.application_ready.connect(desktop._configure_from_bootstrap)
	add_child_autofree(desktop)
	assert_false(desktop.visible,"The early production mount is masked synchronously before its first frame")
	assert_true(desktop._run_configuration_masked)
	assert_false(desktop.open_app(&"shop").ok,"No route may be admitted during readiness masking")
	await _settle()
	assert_false(desktop.is_visible_in_tree())
	startup.available = true
	startup.application_ready.emit()
	assert_true(desktop.visible)
	assert_false(desktop._run_configuration_masked)
	assert_eq(desktop.theme.get_color("face","Desktop"),Color("14201d"))
	assert_eq(desktop.theme.get_color("habitat","Desktop"),Color("0d1514"))
	assert_true(desktop._cached_app_windows.is_empty())
	await _settle()
	assert_same(desktop.get_viewport().gui_get_focus_owner(), desktop.launcher_buttons[&"minesweeper"], "Delayed readiness gives the visible launcher its initial native focus")

class QuickDesktop extends IsolatedDesktop:
	var layout_reads := 0
	func quick_status_safe_rect() -> Rect2:
		layout_reads += 1
		return super.quick_status_safe_rect()

func _quick_desktop(admit: Callable, owner: Node) -> Control:
	var desktop: Control = DESKTOP.instantiate()
	desktop.set_script(QuickDesktop)
	add_child_autofree(desktop)
	desktop.show()
	desktop._foreground_eligible = true
	desktop._host_state = DesktopAppHostState.new()
	desktop._host_state.reset(1)
	desktop._backup_port = ComputerDesktop.BACKUP_PORT.new()
	assert_true(desktop.configure_quick_commands(desktop._backup_port, owner, admit).ok)
	return desktop

func test_quick_input_checks_admission_once_and_retains_blocked_contacts() -> void:
	var owner := preload("res://autoload/InputManager.gd").new()
	autofree(owner)
	var gate := {"open": true, "calls": 0}
	var admit := func() -> bool:
		gate.calls += 1
		return gate.open
	var desktop := _quick_desktop(admit, owner)
	var motion := InputEventMouseMotion.new()
	desktop._input(motion)
	desktop._input(InputEventScreenDrag.new())
	assert_eq(gate.calls, 0)
	var key := InputEventKey.new()
	key.keycode = KEY_Z
	key.pressed = true
	desktop._input(key)
	assert_eq(gate.calls, 1)
	assert_eq(owner.get_held_contact_count(), 1)
	gate.open = false
	desktop._input(motion)
	assert_eq(gate.calls, 2)
	assert_eq(desktop._quick_commands._contact_cutoff, owner.get_contact_generation())
	gate.open = true
	key.pressed = false
	desktop._input(key)
	assert_eq(owner.get_held_contact_count(), 0)
	assert_eq(gate.calls, 3)
	await get_tree().process_frame

func test_quick_status_lays_out_on_publish_and_resumes_after_obstruction() -> void:
	var owner := preload("res://autoload/InputManager.gd").new()
	autofree(owner)
	var desktop := _quick_desktop(func(): return true, owner)
	await get_tree().process_frame
	var quick: Node = desktop._quick_commands
	desktop.layout_reads = 0
	quick._process(0.016)
	assert_eq(desktop.layout_reads, 0)
	desktop._locale = "ja"
	watch_signals(quick.edge)
	quick._publish("saved", {}, quick._source_snapshot())
	assert_eq(desktop.layout_reads, 1)
	assert_true(quick.edge.visible)
	assert_eq(quick.edge.text, "保存しました")
	desktop.status_label.show()
	quick._process(0.016)
	assert_false(quick.edge.visible)
	quick.edge.advance_eligible_time(1.0)
	assert_eq(quick.edge.remaining_seconds, 2.0)
	desktop.status_label.hide()
	quick._process(0.016)
	assert_true(quick.edge.visible)
	assert_signal_emit_count(quick.edge, "status_announced", 1)
	quick.edge.advance_eligible_time(2.0)
	assert_false(quick.edge.visible)
	desktop.layout_reads = 0
	quick._process(0.016)
	assert_eq(desktop.layout_reads, 0)

class MeasuredHost extends DesktopAppHostState:
	var full_reads := 0
	func get_state() -> Dictionary:
		full_reads += 1
		return super.get_state()

class SnapshotHost extends RefCounted:
	var state := {"current_day": 1, "active_app_id": null}
	func get_state() -> Dictionary: return state

func test_shortcuts_follow_live_day_and_app_without_copying_the_window_cache() -> void:
	var owner := preload("res://autoload/InputManager.gd").new()
	autofree(owner)
	var desktop := _quick_desktop(func(): return true, owner)
	await get_tree().process_frame
	var quick: Node = desktop._quick_commands
	var host := MeasuredHost.new()
	desktop._host_state = host
	host.reset(1)
	var launcher := {"day": 1, "app": "", "desktop": desktop.get_instance_id()}
	assert_eq(quick._source_snapshot(), launcher)
	assert_true(quick._admitted())
	quick._process(0.016)
	assert_eq(host.full_reads, 0)
	assert_true(host.open_app(&"contacts", 1).ok)
	assert_false(quick._admitted())
	assert_true(quick._source_snapshot().is_empty())
	desktop._active_id = &"contacts"
	assert_true(quick._admitted())
	var captured: Dictionary = quick._source_snapshot()
	assert_eq(captured.app, "contacts")
	host.reset(2)
	desktop._active_id = &""
	assert_false(quick._admitted())
	assert_eq(captured.app, "contacts")
	assert_true(host.commit_restore({"active_app_id": null, "cached_app_ids": []}).ok)
	assert_false(quick._admitted())
	var fallback := SnapshotHost.new()
	desktop._host_state = fallback
	assert_eq(quick._source_snapshot(), launcher)
	fallback.state.active_app_id = "contacts"
	assert_false(quick._admitted())
