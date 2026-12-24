extends Node

# Own resource requests until completion even when the requesting scene leaves.
const CORE := ["ProfileManager", "SaveManager", "LocalizationManager", "AudioManager",
	"SystemTtsCoordinator", "WindowModeManager", "InputManager", "AccessibilityManager"]
const RUNTIME := ["DialogicBridge", "GameState", "EffectResolver", "SceneRouter", "Dialogic"]
const TITLE := "res://scenes/menu/MenuScene.tscn"
const RUNTIME_SCRIPTS := "res://scripts/application/StartupRuntimeScripts.tres"
var _pending: Array[String] = []
var _active := ""
var _worker_id := -1
var _worker_result: Array[Resource] = []
var _loaded: Dictionary = {}
var _failed: Array[String] = []
var _bootstrap: Node
var _runtime_paths: Array = []
var _runtime_install_index := 0
var _started_from_main_scene := false
var _phase := &"idle"

func _init() -> void:
	# Autoload construction precedes test scripts' deferred setup.
	_install.call_deferred()

func _owner_path(owner: String) -> String:
	return "res://addons/dialogic/Core/DialogicGameHandler.gd" if owner == "Dialogic" else "res://autoload/%s.gd" % owner

func _attach(owner: String, script: Script) -> void:
	var instance: Node = script.new()
	instance.name = owner
	get_tree().root.add_child(instance)

func _install() -> void:
	_bootstrap = load("res://autoload/ApplicationBootstrap.gd").new()
	_bootstrap.name = "ApplicationBootstrap"
	var mode: StringName = _bootstrap._requested_mode_from_debug_args()
	var staged: bool = mode == &"final"
	_bootstrap.staged_startup = staged
	for owner: String in CORE:
		_attach(owner, load(_owner_path(owner)))
	if not staged:
		for owner: String in RUNTIME:
			_attach(owner, load(_owner_path(owner)))
	get_tree().root.add_child(_bootstrap)
	if not staged: return
	var title_result: Dictionary = _bootstrap.start_title()
	if not title_result.get("ok", false):
		get_tree().change_scene_to_file(TITLE)
		return
	_runtime_paths.append(RUNTIME_SCRIPTS)
	queue_resources([TITLE])
	_phase = &"title"

func queue_settings_fonts() -> void:
	var profile := get_node("/root/ProfileManager")
	var percent := int(profile.get_preference(&"preferences.accessibility.text_size", 125))
	var style := str(profile.get_preference(&"preferences.accessibility.font_style", "pixel"))
	queue_resources(load("res://scripts/ui/UiTypography.gd").pending_font_paths(percent, style))

func queue_resources(paths: Array, priority: bool = false) -> void:
	if _phase == &"closing": return
	var added: Array[String] = []
	for path: String in paths:
		if _loaded.has(path) or path in _failed or path == _active or path in added: continue
		if path in _pending:
			if not priority: continue
			_pending.erase(path)
		added.append(path)
	if added.is_empty(): return
	set_process(true)
	if priority: _pending = added + _pending
	else: _pending.append_array(added)

func drop_queued_resources(paths: Array) -> void:
	for path: String in paths:
		_pending.erase(path)

func resources_ready(paths: Array) -> bool:
	for path: String in paths:
		if not _loaded.has(path): return false
	return true

func resources_failed(paths: Array) -> bool:
	for path: String in paths:
		if path in _failed: return true
	return false

func loaded_resource(path: String) -> Resource:
	return _loaded.get(path)

func prioritize_runtime() -> void:
	queue_resources(_runtime_paths, true)

static func _load_one(path: String, result: Array[Resource]) -> void:
	result.append(load(path))

func _exit_tree() -> void:
	if _worker_id != -1: _poll_active(true)

func _poll_active(wait_for_worker: bool = false) -> void:
	if _active.is_empty(): return
	var resource: Resource
	if _worker_id != -1:
		if not wait_for_worker and not WorkerThreadPool.is_task_completed(_worker_id): return
		WorkerThreadPool.wait_for_task_completion(_worker_id)
		_worker_id = -1
		resource = _worker_result.pop_back()
	else:
		var status := ResourceLoader.load_threaded_get_status(_active)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			resource = ResourceLoader.load_threaded_get(_active)
	if resource == null: _failed.append(_active)
	else: _loaded[_active] = resource
	_active = ""

func _process(_delta: float) -> void:
	_poll_active()
	while _active.is_empty() and not _pending.is_empty():
		_active = _pending.pop_front()
		if ResourceLoader.has_cached(_active):
			_loaded[_active] = load(_active)
			_active = ""
			continue
		if _active != RUNTIME_SCRIPTS:
			_worker_id = WorkerThreadPool.add_task(_load_one.bind(_active, _worker_result))
		elif ResourceLoader.load_threaded_request(_active, "", true) != OK:
			_failed.append(_active)
			_active = ""
	match _phase:
		&"idle":
			if _active.is_empty(): set_process(false)
		&"title":
			if resources_failed([TITLE]):
				_phase = &"idle"
				_bootstrap.show_content_error({"code": &"title_load_failed"})
			elif resources_ready([TITLE]):
				var scene := get_tree().current_scene
				_started_from_main_scene = scene != null and scene.scene_file_path == ProjectSettings.get_setting("application/run/main_scene")
				_phase = &"first_draw"
				get_tree().change_scene_to_packed(loaded_resource(TITLE))
		&"first_draw":
			_phase = &"drawing"
			_begin_background_after_title_draw()
		&"runtime":
			if resources_failed(_runtime_paths):
				_phase = &"idle"
				_bootstrap._record_startup_stage_failure(&"load_runtime",
					{"ok": false, "code": &"runtime_load_failed"})
			elif resources_ready(_runtime_paths):
				if _runtime_install_index < RUNTIME.size():
					var end := RUNTIME.size() - 1 if _runtime_install_index == 0 else RUNTIME.size()
					while _runtime_install_index < end:
						var owner: String = RUNTIME[_runtime_install_index]
						_attach(owner, load(_owner_path(owner)))
						_runtime_install_index += 1
				else:
					var prepared: Dictionary = _bootstrap.prepare_runtime()
					_phase = &"wiring" if prepared.get("ok", false) else &"idle"
		&"wiring":
			var result: Dictionary = _bootstrap.advance_runtime()
			if not result.get("ok", false):
				_phase = &"idle"
			elif result.ready:
				_phase = &"idle"
				queue_resources(_bootstrap.BACKGROUND_RESOURCES)

func shutdown() -> void:
	_phase = &"closing"
	_pending.clear()
	set_process(false)
	# Finish the one outstanding request before the engine frees its resource owners.
	while not _active.is_empty():
		_poll_active()
		if not _active.is_empty(): await get_tree().process_frame


func _begin_background_after_title_draw() -> void:
	var rendered := DisplayServer.get_name() != "headless"
	if rendered: await RenderingServer.frame_post_draw
	else: await get_tree().process_frame
	if _phase == &"closing": return
	if rendered and _started_from_main_scene: OS.low_processor_usage_mode = true
	queue_resources(_runtime_paths)
	_phase = &"runtime"
