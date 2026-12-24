extends "res://addons/gut/test.gd"

var _scene_validation_scope := preload("res://tests/support/SceneValidationScope.gd").new()

const TEMPORARY_STORAGE := preload("res://tests/support/TemporaryStorage.gd")

# Task 2 (dwm-p2r.9 Plan 06) freezes the FINAL production bootstrap graph.
#
# WHY THIS FILE EXISTS. Task 3 hashes these exact Bootstrap/project bytes into both Phase-3
# handoff artifacts, and Task 4 then treats them as immutable bindings. Every identity claim the
# artifact makes has to be asserted here first, or the artifact would be recording a wiring that
# nothing actually checks.
#
# WHAT A SECOND INSTANCE WOULD COST:
#   * A second MUTATION GATE: the fatal fence would stop being process-wide -- one subsystem could
#     keep mutating after another had latched.
#   * A second DESKTOP HOST: the persisted active_app_id and the evicted app list would disagree,
#     so a restored save could name an app the host never had open.
#   * A second CHECKPOINT PORT: two journals/sequences, so a restart could resume a checkpoint id
#     the other port never issued.
#
# HOW IT DRIVES BOOTSTRAP. Stages are invoked directly with injected targets rather than through a
# full start(): this suite is about object identity and dispatch counts, and dragging in root
# selection and profile IO would not sharpen a single claim. Bootstrap is built with .new() and
# never added to the tree, so _ready() -- which defers into start() -- never fires.
#
# PARSE HAZARD: GUT treats an inferred-Variant `:=` as a parse error, so locals are annotated.

const BOOTSTRAP := preload("res://autoload/ApplicationBootstrap.gd")
const GAME_STATE := preload("res://autoload/GameState.gd")
const SAVE_MANAGER := preload("res://autoload/SaveManager.gd")
const PROFILE_MANAGER := preload("res://autoload/ProfileManager.gd")
const LOCALIZATION_MANAGER := preload("res://autoload/LocalizationManager.gd")
const AUDIO_MANAGER := preload("res://autoload/AudioManager.gd")
const WINDOW_MODE_MANAGER := preload("res://autoload/WindowModeManager.gd")
const SCENE_ROUTER := preload("res://autoload/SceneRouter.gd")
const INPUT_MANAGER := preload("res://autoload/InputManager.gd")
const ACCESSIBILITY_MANAGER := preload("res://autoload/AccessibilityManager.gd")
const DIALOGIC_BRIDGE := preload("res://autoload/DialogicBridge.gd")
const JSON_STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FAKE_AUDIO_PORT := preload("res://tests/support/FakeAudioPlaybackPort.gd")
const FAKE_GATE := preload("res://tests/support/FakeApplicationMutationGate.gd")
const FAKE_EVICTION := preload("res://tests/support/FakeDesktopEvictionPort.gd")

const EXPECTED_AUTOLOAD_ORDER: Array[String] = ["StartupLoader"]

const EXPECTED_STAGE_ORDER: Array[StringName] = [
	&"select_and_prove_roots",
	&"construct_and_inject_mutation_gate",
	&"construct_identity_issuer_and_contact_commands",
	&"initialize_saves",
	&"initialize_profile",
	&"initialize_localization",
	&"initialize_input",
	&"initialize_accessibility",
	&"initialize_audio",
	&"initialize_window_mode",
	&"initialize_dialogic_bridge",
	&"configure_restore_participants",
	&"configure_scene_gameplay",
	&"publish_application_ready",
]

var _root_counter := 0


class InjectableBootstrap:
	extends "res://autoload/ApplicationBootstrap.gd"
	var injected_targets: Dictionary = {}

	func _target(target_name: StringName) -> Node:
		return injected_targets.get(target_name)


class UnavailableWindowOutput:
	extends RefCounted

	func capture_output() -> Dictionary:
		return {"ok": false, "code": &"window_output_unavailable", "details": {}, "receipt": {}}

	func apply_mode(_mode: String, _size: String) -> Dictionary:
		return {"ok": false, "code": &"window_output_unavailable", "details": {}, "receipt": {}}

	func output_matches(_mode: String, _size: String) -> bool:
		return false

	func restore_output(_snapshot: Dictionary) -> Dictionary:
		return {"ok": false, "code": &"window_output_unavailable", "details": {}, "receipt": {}}


func _isolated_root(label: String) -> String:
	_root_counter += 1
	var result: Dictionary = TEMPORARY_STORAGE.create("%s-%d" % [label, _root_counter])
	assert_true(result.get("ok", false), result.get("message", ""))
	return str(result.get("value", "")) if result.get("ok", false) else ""


## Builds the nine gate targets plus the bootstrap, with the gate and retained identity issuer
## injected exactly as the production stages do. Profile, Audio, and WindowMode then run in their
## production order so WindowMode retains Audio's exact shared Settings transaction owner.
func _make_graph(label: String) -> Dictionary:
	_scene_validation_scope.clear_validation_bindings()
	var root: String = _isolated_root(label)
	if root.is_empty():
		return {}
	var targets := {
		&"ProfileManager": autofree(PROFILE_MANAGER.new()),
		&"GameState": autofree(GAME_STATE.new()),
		&"SaveManager": autofree(SAVE_MANAGER.new()),
		&"LocalizationManager": autofree(LOCALIZATION_MANAGER.new()),
		&"AudioManager": autofree(AUDIO_MANAGER.new(FAKE_AUDIO_PORT.new())),
		&"WindowModeManager": autofree(WINDOW_MODE_MANAGER.new(UnavailableWindowOutput.new())),
		&"SceneRouter": autofree(SCENE_ROUTER.new()),
		&"InputManager": autofree(INPUT_MANAGER.new()),
		&"AccessibilityManager": autofree(ACCESSIBILITY_MANAGER.new()),
		&"DialogicBridge": autofree(DIALOGIC_BRIDGE.new()),
	}
	add_child(targets[&"GameState"])
	targets[&"GameState"].call(&"reset_game")
	var bootstrap: Node = autofree(InjectableBootstrap.new())
	bootstrap.injected_targets = targets
	bootstrap.set("_selected_root", root)
	bootstrap.set("_profile_storage", JSON_STORAGE.new(root))
	var injected: Dictionary = bootstrap.call(&"_construct_and_inject_mutation_gate", &"final")
	assert_true(injected.get("ok", false), str(injected))
	var identity_constructed: Dictionary = bootstrap.call(
		&"_construct_identity_issuer_and_contact_commands")
	assert_true(identity_constructed.get("ok", false), str(identity_constructed))
	var saves_initialized: Dictionary = bootstrap.call(&"_run_stage", &"initialize_saves", &"final")
	assert_true(saves_initialized.get("ok", false), str(saves_initialized))
	var profile_initialized: Dictionary = bootstrap.call(&"_run_stage", &"initialize_profile", &"final")
	assert_true(profile_initialized.get("ok", false), str(profile_initialized))
	var audio_initialized: Dictionary = bootstrap.call(&"_run_stage", &"initialize_audio", &"final")
	assert_true(audio_initialized.get("ok", false), str(audio_initialized))
	var window_initialized: Dictionary = bootstrap.call(&"_run_stage", &"initialize_window_mode", &"final")
	assert_true(window_initialized.get("ok", false), str(window_initialized))
	assert_same(targets[&"WindowModeManager"].call(&"get_settings_output_transactions"),
		targets[&"AudioManager"].call(&"get_settings_output_transactions"))
	var checkpoint_port: RefCounted = bootstrap.get("_retained_checkpoint_port")
	return {"bootstrap": bootstrap, "targets": targets, "checkpoint_port": checkpoint_port, "root": root}


class BackgroundLoader extends "res://autoload/StartupLoader.gd":
	func _install() -> void: pass

class RecordingLoader extends BackgroundLoader:
	var attached: Array[String] = []
	func _attach(owner: String, script: Script) -> void:
		attached.append(owner)

class BackgroundBootstrap extends Node:
	const BACKGROUND_RESOURCES := BOOTSTRAP.BACKGROUND_RESOURCES
	var runtime_ready := false
	var finish := false
	func advance_runtime() -> Dictionary:
		runtime_ready = finish
		return {"ok": true, "ready": runtime_ready}

func test_entire_profile_reset_requires_idle_title_without_live_session() -> void:
	var app := InjectableBootstrap.new()
	app.staged_startup = true
	add_child_autofree(app)
	var game: Node = autofree(GAME_STATE.new())
	var router: Node = autofree(SCENE_ROUTER.new())
	var saves: Node = autofree(SAVE_MANAGER.new())
	app.injected_targets = {&"GameState": game, &"SceneRouter": router, &"SaveManager": saves}
	var gate := ApplicationMutationGate.new()
	app._application_gate = gate
	var prior := get_tree().current_scene
	var title := Node.new()
	get_tree().root.add_child(autofree(title))
	title.scene_file_path = "res://scenes/menu/MenuScene.tscn"
	get_tree().current_scene = title
	assert_false(app.is_profile_reset_admitted(), "runtime reconciliation is still pending")
	app.runtime_ready = true
	assert_true(app.is_profile_reset_admitted())
	var lease := gate.acquire(&"restore")
	assert_false(app.is_profile_reset_admitted(), "a restore owns this title")
	assert_true(gate.release(&"restore", lease.value.token).ok)
	game._live_session_active = true
	assert_false(app.is_profile_reset_admitted(), "a mounted run still owns the profile")
	game._live_session_active = false
	assert_true(app.is_profile_reset_admitted())
	get_tree().current_scene = prior
	assert_false(app.is_profile_reset_admitted(), "a route id alone does not establish the title")


func test_optional_resources_are_queued_only_after_runtime_ready() -> void:
	var loader: Node = autofree(BackgroundLoader.new())
	var bootstrap: Node = autofree(BackgroundBootstrap.new())
	loader._bootstrap = bootstrap
	loader._phase = &"wiring"
	loader._process(0.0)
	assert_false(bootstrap.runtime_ready)
	assert_true(loader._pending.is_empty(), "Optional resources cannot compete with required startup")
	bootstrap.finish = true
	loader._process(0.0)
	assert_true(bootstrap.runtime_ready)
	assert_eq(loader._phase, &"idle")
	assert_eq(loader._pending, BOOTSTRAP.BACKGROUND_RESOURCES, "The same loader retains idle prewarming")
	var required_paths: Array[String] = []
	for script: Script in load(loader.RUNTIME_SCRIPTS).get_meta("scripts"):
		required_paths.append(script.resource_path)
	for owner: String in loader.RUNTIME:
		assert_has(required_paths, loader._owner_path(owner))
	for path: String in BOOTSTRAP.BACKGROUND_RESOURCES:
		assert_false(path in required_paths, "Optional views cannot hold runtime readiness")


func test_runtime_preloads_dialogic_indexers_and_registered_events() -> void:
	var expected: Array[String] = []
	for indexer: DialogicIndexer in DialogicUtil.get_indexers():
		if indexer.this_folder == "res://addons/dialogic/Modules/StyleEditor":
			assert_true(indexer._get_events().is_empty())
			assert_true(indexer._get_subsystems().is_empty())
			assert_true(indexer._get_special_resources().is_empty())
			assert_true(indexer._get_text_effects().is_empty())
			assert_true(indexer._get_text_modifiers().is_empty())
			continue
		expected.append(indexer.get_script().resource_path)
		for path: String in indexer._get_events():
			expected.append(path)
	var loaded: Array[String] = []
	for script: Script in load(BackgroundLoader.RUNTIME_SCRIPTS).get_meta("scripts"):
		if script.resource_path.begins_with("res://addons/dialogic/Modules/"):
			loaded.append(script.resource_path)
	expected.sort()
	loaded.sort()
	assert_false(expected.is_empty())
	assert_eq(loaded, expected)


func test_runtime_groups_lightweight_owners_and_leaves_dialogic_its_own_frame() -> void:
	var loader: RecordingLoader = autofree(RecordingLoader.new())
	loader._phase = &"runtime"
	loader._runtime_paths = [loader.RUNTIME_SCRIPTS]
	loader._loaded[loader.RUNTIME_SCRIPTS] = load(loader.RUNTIME_SCRIPTS)
	loader._process(0.0)
	assert_eq(loader.attached, ["DialogicBridge", "GameState", "EffectResolver", "SceneRouter"])
	loader._process(0.0)
	assert_eq(loader.attached, loader.RUNTIME)
	assert_eq(loader._phase, &"runtime")


func test_queue_coalesces_repeated_paths_without_reordering_priority() -> void:
	var loader: BackgroundLoader = autofree(BackgroundLoader.new())
	loader.queue_resources(["a", "b", "a", "c"])
	assert_eq(loader._pending, ["a", "b", "c"])
	loader.queue_resources(["b", "d", "b"], true)
	assert_eq(loader._pending, ["b", "d", "a", "c"])
	loader.drop_queued_resources(["b", "d"])
	assert_eq(loader._pending, ["a", "c"])


func test_settings_prefetch_skips_resolved_faces_and_unselected_sizes() -> void:
	var fonts := GDScript.new()
	fonts.source_code = FileAccess.get_file_as_string("res://scripts/ui/UiTypography.gd")
	assert_eq(fonts.reload(), OK)
	var paths: Array[String] = fonts.pending_font_paths(125, "pixel")
	assert_eq(paths.size(), 5)
	for path: String in paths:
		assert_string_contains(path, "fusion-pixel-10px-")
	var primary: FontFile = fonts.font("en", 125)
	paths.erase(primary.resource_path)
	assert_eq(paths.size(), 4)
	assert_eq(fonts.pending_font_paths(125, "pixel"), paths)
	assert_eq(fonts.pending_font_paths(150, "readable").size(), 5)
	assert_eq(fonts.pending_font_paths(100, "pixel").size(), 5)
	assert_true(fonts.pending_font_paths(80, "pixel").is_empty())


func test_idle_loader_wakes_for_new_resources() -> void:
	var loader: Node = add_child_autofree(BackgroundLoader.new())
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(loader.is_processing())
	var paths := ["res://scripts/domain/contact/SevenDayCalendar.gd"]
	loader.queue_resources(paths)
	assert_true(loader.is_processing())
	var deadline := Time.get_ticks_msec() + 5000
	while not loader.resources_ready(paths) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	assert_true(loader.resources_ready(paths))
	assert_false(loader.is_processing())
	loader.queue_resources(paths, true)
	assert_false(loader.is_processing())


func test_leaving_tree_collects_the_active_resource_before_reuse() -> void:
	var loader: BackgroundLoader = add_child_autofree(BackgroundLoader.new())
	var paths := []
	for index in 2:
		var path := "user://background_%d_%d.tres" % [loader.get_instance_id(), index]
		var resource := Resource.new()
		resource.set_meta("index", index)
		assert_eq(ResourceSaver.save(resource, path), OK)
		paths.append(path)
	loader.queue_resources(paths)
	loader._process(0.0)
	assert_eq(loader._active, paths[0])
	remove_child(loader)
	assert_true(loader.resources_ready([paths[0]]))
	assert_eq(loader._active, "")
	add_child(loader)
	loader._process(0.0)
	await loader.shutdown()
	assert_true(loader.resources_ready(paths))
	for index in paths.size():
		var loaded := loader.loaded_resource(paths[index])
		assert_not_null(loaded)
		if loaded != null: assert_eq(loaded.get_meta("index"), index)
		assert_eq(DirAccess.remove_absolute(paths[index]), OK)


func test_failed_background_request_releases_path_for_another_loader() -> void:
	for closing in [false, true]:
		var loader: BackgroundLoader = add_child_autofree(BackgroundLoader.new())
		var path := "user://missing_background_%d.tres" % loader.get_instance_id()
		loader.queue_resources([path])
		loader._process(0.0)
		assert_eq(loader._active, path)
		if closing:
			await loader.shutdown()
		else:
			var deadline := Time.get_ticks_msec() + 5000
			while loader._active != "" and Time.get_ticks_msec() < deadline:
				await get_tree().process_frame
			assert_true(loader.resources_failed([path]))
		assert_eq(loader._active, "")
		assert_false(loader.resources_ready([path]))
		assert_eq(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)
		assert_engine_error("Cannot open file")
		assert_engine_error("Failed loading resource")
		assert_eq(ResourceSaver.save(Resource.new(), path), OK)
		var retry: BackgroundLoader = add_child_autofree(BackgroundLoader.new())
		retry.queue_resources([path])
		retry._process(0.0)
		await retry.shutdown()
		assert_true(retry.resources_ready([path]))
		assert_not_null(retry.loaded_resource(path))
		assert_eq(DirAccess.remove_absolute(path), OK)


func test_startup_loader_owns_autoload_installation() -> void:
	var text := FileAccess.get_file_as_string("res://project.godot")
	var section := text.get_slice("[autoload]", 1).get_slice("[", 0)
	var found: Array[String] = []
	for line: String in section.split("\n"):
		var trimmed := line.strip_edges()
		if trimmed.is_empty() or not trimmed.contains("="):
			continue
		found.append(trimmed.get_slice("=", 0).strip_edges())
	assert_eq(found, EXPECTED_AUTOLOAD_ORDER,
		"one loader installs the title and runtime owners in phases")


func test_master_stage_order_is_frozen() -> void:
	var bootstrap: Node = autofree(BOOTSTRAP.new())
	assert_eq(bootstrap.get("STAGE_ORDER"), EXPECTED_STAGE_ORDER)
	assert_eq(bootstrap.get("FINAL_GATE_TARGETS").size(), 9, "exactly nine gate targets")


func test_exactly_nine_targets_retain_one_shared_gate_identity() -> void:
	var made := _make_graph("gate-identity")
	if made.is_empty():
		return
	var bootstrap: Node = made["bootstrap"]
	var gate: Object = bootstrap.get("_application_gate")
	assert_not_null(gate)
	var state: Dictionary = bootstrap.call(&"get_startup_state")
	var injection: Dictionary = state["gate_injection"]
	assert_eq(int(injection["factory_invocation_count"]), 1, "the gate is constructed exactly once")
	assert_eq((injection["targets"] as Array).size(), 9)
	assert_eq((injection["target_instance_ids"] as Array).size(), 9)
	for retained_id: Variant in injection["target_instance_ids"]:
		assert_eq(int(retained_id), gate.get_instance_id(), "every target retained the ONE gate")
	assert_eq(injection["targets"], Array(bootstrap.get("FINAL_GATE_TARGETS")),
		"the nine targets are injected in the frozen order")
	# GameState reports that same identity to its adapters, without exposing the fence.
	assert_eq(int(made["targets"][&"GameState"].call(&"get_mutation_gate_instance_id")),
		gate.get_instance_id())


func test_incomplete_and_replacement_gates_leave_every_manager_bound_to_the_original() -> void:
	var made := _make_graph("gate-replacement")
	if made.is_empty(): return
	var original: Object = made.bootstrap.get("_application_gate")
	var incomplete := RefCounted.new()
	incomplete.add_user_signal("capability_changed")
	var replacement := FAKE_GATE.new()
	for name: StringName in made.targets:
		var manager: Node = made.targets[name]
		if name == &"AccessibilityManager":
			assert_true(manager.configure_mutation_gate(original).ok)
		var refused: Dictionary = manager.configure_mutation_gate(incomplete)
		assert_eq(refused.code, &"invalid_mutation_gate", name)
		if name in [&"GameState", &"SaveManager"]:
			assert_eq(refused.message, "missing method: acquire", name)
		assert_eq(manager.configure_mutation_gate(replacement).code, &"mutation_gate_already_configured", name)
		var rebound: Dictionary = manager.configure_mutation_gate(original)
		assert_true(rebound.value.already_configured, name)
		assert_eq(rebound.value.gate_instance_id, original.get_instance_id(), name)


func test_one_desktop_host_is_shared_by_route_restore_and_the_direct_checkpoint_provider() -> void:
	var made := _make_graph("desktop-host")
	if made.is_empty():
		return
	var bootstrap: Node = made["bootstrap"]
	var participants: Dictionary = bootstrap.call(&"_configure_restore_participants")
	assert_true(participants.get("ok", false), str(participants))
	var host: Object = bootstrap.get("_desktop_host_state")
	assert_not_null(host, "the restore stage constructs the ONE process-lifetime host")
	# The direct checkpoint provider reads that SAME host.
	assert_true(made["checkpoint_port"].configure_desktop_context_provider(host).get("ok", false))
	assert_same(made["checkpoint_port"].get("_desktop_context_provider"), host)
	# Replay never builds a second host.
	assert_true(bootstrap.call(&"_configure_restore_participants").get("ok", false))
	assert_same(bootstrap.get("_desktop_host_state"), host)


func test_the_stable_active_app_callable_keeps_its_identity_and_returns_raw_json_values() -> void:
	var made := _make_graph("active-app-callable")
	if made.is_empty():
		return
	var bootstrap: Node = made["bootstrap"]
	# BEFORE host injection the stable Callable returns raw JSON null -- never a wrapper.
	var before: Variant = bootstrap.call(&"_active_app_id_context")
	assert_null(before, "an uninjected host reports raw JSON null")
	bootstrap.call(&"_configure_checkpoint_providers")
	var first_bundle: Dictionary = bootstrap.get("_checkpoint_provider_bundle")
	var first_callable: Callable = first_bundle["active_app_id"]
	assert_true(bootstrap.call(&"_configure_restore_participants").get("ok", false))
	# AFTER host injection the SAME Callable object answers; nothing was replaced.
	var second_bundle: Dictionary = bootstrap.get("_checkpoint_provider_bundle")
	var second_callable: Callable = second_bundle["active_app_id"]
	assert_eq(second_callable.get_object_id(), first_callable.get_object_id(),
		"the stable Callable identity is never replaced by host injection")
	assert_eq(String(second_callable.get_method()), String(first_callable.get_method()))
	var after: Variant = bootstrap.call(&"_active_app_id_context")
	assert_true(after == null or typeof(after) == TYPE_STRING,
		"the provider returns a raw registered app-ID String or JSON null, never a CommandResult")
	assert_false(typeof(after) == TYPE_DICTIONARY, "never a CommandResult wrapper")


func test_exactly_one_day_changed_connection_dispatches_one_eviction_command() -> void:
	var made := _make_graph("day-change")
	if made.is_empty():
		return
	var bootstrap: Node = made["bootstrap"]
	var game_state: Node = made["targets"][&"GameState"]
	assert_true(bootstrap.call(&"_configure_restore_participants").get("ok", false))
	assert_eq(game_state.day_changed.get_connections().size(), 0, "nothing connected yet")
	bootstrap.call(&"_connect_desktop_day_change", game_state)
	assert_eq(game_state.day_changed.get_connections().size(), 1,
		"Bootstrap owns exactly one day_changed connection")
	# An identical replay never adds a second connection.
	bootstrap.call(&"_connect_desktop_day_change", game_state)
	assert_eq(game_state.day_changed.get_connections().size(), 1)

	var eviction: RefCounted = FAKE_EVICTION.new()
	var registered: Dictionary = bootstrap.call(&"register_desktop_eviction_port", eviction)
	assert_true(registered.get("ok", false), str(registered))
	# The same port is idempotent; a different one is refused.
	assert_true(bootstrap.call(&"register_desktop_eviction_port", eviction)
		.get("value", {}).get("already_configured", false))
	assert_eq(bootstrap.call(&"register_desktop_eviction_port", FAKE_EVICTION.new()).get("code"),
		&"desktop_eviction_port_already_configured")

	game_state.emit_signal("day_changed", 2)
	assert_eq(int(eviction.get_call_counts()["dispatch_desktop_eviction"]), 1,
		"one day change dispatches exactly one eviction command")
	var command: Dictionary = eviction.get("_last_command")
	assert_eq(str(command["command_id"]), "desktop-day:2")
	assert_eq(str(command["kind"]), "evict_cached_apps")
	assert_eq(int(command["day"]), 2)
	assert_eq(typeof(command["app_ids"]), TYPE_ARRAY)
	assert_false(bootstrap.get("_application_gate").is_fatal_latched(),
		"a successful dispatch latches nothing")


func test_a_missing_eviction_port_latches_one_primitive_validated_fatal() -> void:
	var made := _make_graph("eviction-missing")
	if made.is_empty():
		return
	var bootstrap: Node = made["bootstrap"]
	var game_state: Node = made["targets"][&"GameState"]
	assert_true(bootstrap.call(&"_configure_restore_participants").get("ok", false))
	bootstrap.call(&"_connect_desktop_day_change", game_state)
	var gate: Object = bootstrap.get("_application_gate")
	game_state.emit_signal("day_changed", 3)
	assert_true(gate.is_fatal_latched(), "a missing dispatch port is fatal")
	# The retained failure is primitive-validated, and every later guard returns it unchanged.
	var guarded: Dictionary = gate.guard_external(&"any_later_operation")
	assert_false(guarded.get("ok", false))
	assert_eq(guarded.get("code"), &"APPLICATION_FATAL")
	var failure: Dictionary = guarded["details"]["failure"]
	for key: String in ["source", "phase", "code", "details"]:
		assert_true(failure.has(key), "retained failure key " + key)
	assert_eq(typeof(failure["details"]), TYPE_DICTIONARY)
	assert_eq(str(failure["source"]), "desktop")


func test_each_stage_failure_returns_one_fatal_result_and_never_reaches_readiness() -> void:
	# Injecting a missing target at each stage must stop startup there: no later stage runs and
	# readiness is never published.
	var failures := {
		&"initialize_window_mode": &"WindowModeManager",
		&"initialize_saves": &"SaveManager",
		&"configure_restore_participants": &"SaveManager",
	}
	for stage_id: StringName in failures:
		var made := _make_graph("stage-fail-%s" % stage_id)
		if made.is_empty():
			return
		var bootstrap: Node = made["bootstrap"]
		var targets: Dictionary = bootstrap.injected_targets.duplicate()
		targets.erase(failures[stage_id])
		bootstrap.injected_targets = targets
		var result: Dictionary = bootstrap.call(&"_run_stage", stage_id, &"final")
		assert_false(result.get("ok", false), String(stage_id))
		assert_true(result.has("code"), String(stage_id))
		var state: Dictionary = bootstrap.call(&"get_startup_state")
		assert_false(bool(state["ready"]), "%s never publishes readiness" % stage_id)
		assert_false(&"publish_application_ready" in (state["completed_stages"] as Array))


class TitleBootstrap extends InjectableBootstrap:
	func _select_and_prove_roots(_mode: StringName) -> Dictionary:
		return {"ok": true}


func test_title_core_initializes_profile_before_runtime_and_reuses_one_gate() -> void:
	_scene_validation_scope.clear_validation_bindings()
	var root := _isolated_root("title-core")
	var bootstrap: Node = autofree(TitleBootstrap.new())
	bootstrap.set("_selected_root", root)
	bootstrap.set("_profile_storage", JSON_STORAGE.new(root))
	bootstrap.injected_targets = {
		&"ProfileManager": autofree(PROFILE_MANAGER.new()),
		&"SaveManager": autofree(SAVE_MANAGER.new()),
		&"LocalizationManager": autofree(LOCALIZATION_MANAGER.new()),
		&"AudioManager": autofree(AUDIO_MANAGER.new(FAKE_AUDIO_PORT.new())),
		&"WindowModeManager": autofree(WINDOW_MODE_MANAGER.new(UnavailableWindowOutput.new())),
		&"InputManager": autofree(INPUT_MANAGER.new()),
		&"AccessibilityManager": autofree(ACCESSIBILITY_MANAGER.new()),
	}
	watch_signals(bootstrap)
	var title: Dictionary = bootstrap.start_title()
	assert_true(title.get("ok", false), str(title))
	if not title.get("ok", false): return
	var state: Dictionary = bootstrap.get_startup_state()
	assert_true(state.title_ready)
	assert_false(state.ready)
	assert_eq(state.completed_stages, EXPECTED_STAGE_ORDER.slice(0, 10))
	assert_signal_not_emitted(bootstrap, "application_ready")
	assert_false(bootstrap.injected_targets.has(&"GameState"))
	assert_false(bootstrap.injected_targets.has(&"SceneRouter"))
	var gate: Object = bootstrap.get("_application_gate")
	var issuer: Object = bootstrap.get("_desktop_identity_nonce_issuer")
	bootstrap.injected_targets[&"DialogicBridge"] = autofree(DIALOGIC_BRIDGE.new())
	bootstrap.injected_targets[&"GameState"] = autofree(GAME_STATE.new())
	add_child(bootstrap.injected_targets[&"GameState"])
	bootstrap.injected_targets[&"SceneRouter"] = autofree(SCENE_ROUTER.new())
	var prepared: Dictionary = bootstrap.prepare_runtime()
	assert_true(prepared.get("ok", false), str(prepared))
	assert_same(bootstrap.get("_application_gate"), gate)
	assert_same(bootstrap.get("_desktop_identity_nonce_issuer"), issuer)
	state = bootstrap.get_startup_state()
	assert_eq(state.gate_injection.factory_invocation_count, 1)
	assert_eq(state.gate_injection.targets.size(), 9)
	for id: int in state.gate_injection.target_instance_ids:
		assert_eq(id, gate.get_instance_id())


func before_each() -> void:
	_scene_validation_scope.install()

func after_each() -> void:
	_scene_validation_scope.restore()
