extends SceneTree
## Isolated Windows runner only. Root launches it in a disposable test user root.
## It moves the real main window, restores the entry capsule even after failed
## assertions, and uses memory-only Profile storage and a silent Audio port.

const PORT := preload("res://scripts/display/WindowModePort.gd")
const MANAGER := preload("res://autoload/WindowModeManager.gd")
const PROFILE := preload("res://autoload/ProfileManager.gd")
const AUDIO := preload("res://autoload/AudioManager.gd")
const AUDIO_PORT := preload("res://tests/support/FakeAudioPlaybackPort.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const GATE := preload("res://scripts/application/transaction/ApplicationMutationGate.gd")
const PATH := &"preferences.display.window_mode"
const DESTINATION := "user://evidence/settings_window/native-window.json"

var _port: RefCounted
var _original: Dictionary = {}
var _checks: Array = []
var _states: Dictionary = {}
var _failed := false
var _profile: Node
var _audio: Node
var _manager: Node

func _initialize() -> void:
	# Capture before deferred setup or manager initialization can change the mode.
	_port = PORT.new()
	var captured: Dictionary = _port.capture_output()
	_check(captured.get("ok", false), "capture_entry_window")
	if captured.get("ok", false):
		_original = captured.value.duplicate(true)
		_states.entry = _serialize(_original)
	call_deferred("_run")

func _run() -> void:
	if not _original.is_empty():
		await _verify_port()
		if not _failed: await _verify_manager_pipeline()
	# No test failure may bypass cleanup of a captured physical window.
	if is_instance_valid(_manager): _manager.free()
	if is_instance_valid(_audio): _audio.free()
	if is_instance_valid(_profile): _profile.free()
	if not _original.is_empty():
		var restored: Dictionary = _port.restore_output(_original)
		_check(restored.get("ok", false), "restore_entry_window")
		var observed: Dictionary = _port.capture_output()
		var matches: bool = observed.get("ok", false) and observed.get("value", {}) == _original
		if observed.get("ok", false) and _original.mode == DisplayServer.WINDOW_MODE_MAXIMIZED:
			matches = observed.value.mode == _original.mode and observed.value.borderless == _original.borderless \
				and observed.value.screen == _original.screen
		_check(matches, "entry_output_readback")
		if observed.get("ok", false): _states.restored = _serialize(observed.value)
	var directory := ProjectSettings.globalize_path(DESTINATION.get_base_dir())
	var created := DirAccess.make_dir_recursive_absolute(directory)
	_check(created == OK or created == ERR_ALREADY_EXISTS, "evidence_directory")
	var file := FileAccess.open(DESTINATION, FileAccess.WRITE)
	_check(file != null, "evidence_file")
	if file != null:
		file.store_string(JSON.stringify({"ok": not _failed, "backend": DisplayServer.get_name(),
			"checks": _checks, "states": _states,
			"scope": "Native main-window geometry and real mode/size Profile commits; memory-only storage, fake silent audio; no audible or GPU typography claim."}, "\t"))
		file.close()
	print("WINDOW_MODE_NATIVE_VERIFIED checks=%d ok=%s evidence=%s" % [_checks.size(), not _failed, DESTINATION])
	quit(1 if _failed else 0)

func _verify_port() -> void:
	var borderless: Dictionary = _port.apply_mode("borderless")
	_check(borderless.get("ok", false), "apply_borderless")
	_check(_port.output_matches("borderless"), "borderless_native_readback")
	var observed: Dictionary = _port.capture_output()
	if observed.get("ok", false):
		_states.borderless = _serialize(observed.value)
		_check(_port.output_matches("borderless"), "borderless_native_geometry_or_managed_mode")
		var repeated: Dictionary = _port.apply_mode("borderless")
		_check(repeated.get("ok", false), "repeat_borderless")
		_check(_port.capture_output().get("value", {}) == observed.value, "repeat_borderless_exact_readback")
		var unchanged: Dictionary = _port.restore_output(observed.value)
		_check(unchanged.get("ok", false), "restore_matching_borderless")
		_check(_port.capture_output().get("value", {}) == observed.value, "restore_matching_borderless_exact_readback")
	else:
		_check(false, "capture_borderless")
	await _verify_settled_borderless("port")
	if _failed: return
	var windowed: Dictionary = _port.apply_mode("windowed")
	_check(windowed.get("ok", false), "apply_windowed")
	_check(_port.output_matches("windowed"), "windowed_native_readback")
	observed = _port.capture_output()
	if observed.get("ok", false):
		_states.windowed = _serialize(observed.value)
		var usable := DisplayServer.screen_get_usable_rect(observed.value.screen)
		_check(usable.encloses(Rect2i(observed.value.position, observed.value.size)), "windowed_fits_current_monitor")
		if "1280x720" in _port.get_available_window_sizes():
			_check(observed.value.size == Vector2i(1280, 720), "windowed_1280_by_720")
	else:
		_check(false, "capture_windowed")

func _verify_manager_pipeline() -> void:
	var files := FILES.new()
	_profile = PROFILE.new()
	root.add_child(_profile)
	var initialized: Dictionary = _profile.initialize(STORAGE.new("window-native.memory", files))
	_check(initialized.get("ok", false), "memory_profile_initialized")
	if not initialized.get("ok", false): return
	var gate := GATE.new()
	_check(_profile.configure_mutation_gate(gate).ok, "profile_gate")
	_audio = AUDIO.new(AUDIO_PORT.new())
	root.add_child(_audio)
	_check(_audio.configure_mutation_gate(gate).ok, "audio_gate")
	initialized = _audio.initialize(_profile)
	_check(initialized.get("ok", false), "silent_audio_initialized")
	if not initialized.get("ok", false): return
	_manager = MANAGER.new(_port)
	root.add_child(_manager)
	_check(_manager.configure_mutation_gate(gate).ok, "window_gate")
	initialized = _manager.initialize(_profile, _audio.get_settings_output_transactions())
	_check(initialized.get("ok", false), "window_manager_initialized")
	if not initialized.get("ok", false): return
	_check(_profile.get_preference(PATH) == "borderless", "fresh_profile_borderless")
	_check(_manager.get_applied_mode() == "borderless" and _port.output_matches("borderless"), "fresh_native_borderless")
	await _verify_settled_borderless("manager")
	if _failed: return
	_check(_manager.commit_settings_window_preference("native-window-verification", "windowed").ok, "select_windowed_before_commit_proof")
	var revision: int = _profile.get_profile_revision()
	var published: Array = []
	_profile.preference_changed.connect(func(path, value): published.append([String(path), value]))
	var committed: Dictionary = _manager.commit_settings_window_preference("native-window-verification", "borderless")
	_check(committed.get("ok", false), "manager_commit_borderless")
	_check(_profile.get_profile_revision() == revision + 1, "exactly_one_profile_revision")
	_check(published == [[String(PATH), "borderless"]], "exactly_one_preference_publication")
	_check(_profile.get_preference(PATH) == "borderless", "committed_profile_mode")
	_check(_manager.get_applied_mode() == "borderless" and _port.output_matches("borderless"), "committed_native_mode")
	_check(not gate.is_fatal_latched(), "shared_gate_healthy")
	var observed: Dictionary = _port.capture_output()
	if observed.get("ok", false): _states.manager_commit = _serialize(observed.value)
	_check(_manager.commit_settings_window_preference("native-window-verification", "windowed").ok, "return_to_windowed")
	for id: String in _manager.get_available_window_sizes():
		var changed: Dictionary = _manager.commit_settings_window_size("native-window-verification", id)
		_check(changed.get("ok", false), "manager_size_" + id)
		_check(_profile.get_preference(&"preferences.display.window_size") == id, "profile_size_" + id)
		_check(_port.output_matches("windowed", id), "native_size_" + id)
		_check(not gate.is_fatal_latched(), "size_gate_healthy_" + id)

	var reset: Dictionary = _audio.get_settings_output_transactions().commit_settings_profile_reset(
		"native-window-verification", &"reset_preferences", _profile.get_profile_revision())
	_check(reset.get("ok", false), "reset_preferences")
	_check(_profile.get_preference(PATH) == "borderless", "reset_profile_borderless")
	_check(_manager.get_applied_mode() == "borderless" and _port.output_matches("borderless"), "reset_native_borderless")
	await _verify_settled_borderless("reset")
	if not _failed: await _time_settings_geometry()


func _time_settings_geometry() -> void:
	for cycle: int in 4:
		for value: String in ["windowed", "1600x900", "1280x720", "borderless"]:
			var resizing := value.contains("x")
			if resizing and value not in _manager.get_available_window_sizes(): continue
			if resizing and value == _manager.get_applied_size(): continue
			var previous: int = _profile.get_profile_revision()
			var previous_size := root.size
			var start := Time.get_ticks_usec()
			var status: Dictionary
			if resizing: status = _manager.commit_settings_window_size("window-timing", value)
			else: status = _manager.commit_settings_window_preference("window-timing", value)
			var committed := Time.get_ticks_usec()
			_check(status.get("ok", false), "timed_commit_" + value)
			if not status.get("ok", false): return
			var expected: Dictionary = _port.capture_output()
			_check(expected.ok, "capture_after_commit")
			if not expected.ok: return
			var target_size: Vector2i = expected.value.size
			var arrived := false
			var frames := 0
			var drawn := committed
			while frames < 60:
				await RenderingServer.frame_post_draw
				drawn = Time.get_ticks_usec()
				frames += 1
				arrived = root.size != previous_size if value == "borderless" else root.size == target_size
				if arrived: break
			_check(arrived, "drawn_geometry_change")
			if value == "borderless":
				var output: Array = []
				var status_code := OS.execute("pwsh", PackedStringArray(["-NoProfile", "-NonInteractive", "-File", ProjectSettings.globalize_path("res://tools/testing/Get-NativeWindowBounds.ps1"), "-GodotProcessId", str(OS.get_process_id())]), output, true)
				var physical: Variant = JSON.parse_string("".join(output)) if status_code == 0 else null
				_check(physical is Dictionary and physical.client == physical.work_area, "timed_borderless_client_fills_work_area")
				if physical is Dictionary: target_size = Vector2i(int(physical.client.size[0]), int(physical.client.size[1]))
			_check(_port.output_matches(_manager.get_applied_mode(), _manager.get_applied_size()), "native_target_geometry")
			_check(_profile.get_profile_revision() == previous + 1, "one_timed_revision")
			_check(_profile.get_preference(&"preferences.display.window_size" if resizing else PATH) == value, "stored_target")
			if _failed: return
			print("WINDOW_TIMING ", JSON.stringify({"cycle": cycle, "target": value, "width": target_size.x, "height": target_size.y, "drawn_width": root.size.x, "drawn_height": root.size.y,
				"commit_us": committed - start, "first_draw_us": drawn - start, "frames": frames}))


func _verify_settled_borderless(label: String) -> void:
	# Physical desktop bounds, not Godot's adjusted size or mode label, must stay fixed.
	var previous_client: Dictionary = {}
	for sample: String in ["settled", "stable"]:
		for frame: int in 3: await process_frame
		var key := label + "_" + sample
		var observed: Dictionary = _port.capture_output()
		_check(observed.get("ok", false), key + "_capture")
		if not observed.get("ok", false): return
		_states[key] = _serialize(observed.value)
		_check(_port.output_matches("borderless"), key + "_borderless")
		var output: Array = []
		var status := OS.execute("pwsh", PackedStringArray(["-NoProfile", "-NonInteractive", "-File",
			ProjectSettings.globalize_path("res://tools/testing/Get-NativeWindowBounds.ps1"),
			"-GodotProcessId", str(OS.get_process_id())]), output, true)
		_check(status == 0, key + "_win32_bounds_query")
		if status != 0:
			printerr(output)
			return
		var parsed: Variant = JSON.parse_string("".join(output))
		_check(parsed is Dictionary, key + "_win32_bounds_report")
		if not parsed is Dictionary: return
		_states[key + "_win32"] = parsed
		_check(parsed.client == parsed.work_area, key + "_exact_win32_usable_bounds")
		if not previous_client.is_empty():
			_check(parsed.client == previous_client, key + "_physical_bounds_unchanged")
		previous_client = parsed.client

func _serialize(snapshot: Dictionary) -> Dictionary:
	return {"owner_id": snapshot.owner_id, "mode": snapshot.mode, "borderless": snapshot.borderless,
		"screen": snapshot.screen, "position": [snapshot.position.x, snapshot.position.y],
		"size": [snapshot.size.x, snapshot.size.y]}

func _check(condition: bool, label: String) -> void:
	_checks.append({"check": label, "ok": condition})
	if not condition:
		_failed = true
		printerr("WINDOW_MODE_NATIVE_FAILED ", label)
