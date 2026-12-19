extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("StartupLoader").set_process(false)
	var profile := preload("res://autoload/ProfileManager.gd").new()
	var port := preload("res://scripts/audio/AudioPlaybackPort.gd").new()
	var manager := preload("res://autoload/AudioManager.gd").new(port)
	var initial := manager.initialize(profile)
	if not initial.ok:
		push_error(str(initial))
		quit(1)
		return
	var ok: bool
	if OS.get_cmdline_user_args().has("--scene"):
		ok = _measure_scene(manager)
	elif OS.get_cmdline_user_args().has("--cues"):
		ok = await _measure_cues(manager)
	elif OS.get_cmdline_user_args().has("--restore"):
		ok = _measure_restore(manager)
	elif OS.get_cmdline_user_args().has("--buses"):
		ok = _measure_buses(port)
	else:
		ok = _measure_settings(manager, initial.value)
	var stopped := await manager.shutdown()
	manager.free()
	profile.free()
	quit(0 if ok and stopped.ok else 1)


func _measure_settings(manager: Node, settings: Dictionary) -> bool:
	var candidate := settings.duplicate(true)
	for sample in 19:
		var start := Time.get_ticks_usec()
		for i in 500:
			candidate[&"music"].volume = 0.25 if i % 2 else 0.75
			if not manager._apply_settings_output(candidate).ok:
				return false
		var output := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in 500:
			if not manager.apply_profile_preferences().ok:
				return false
		var apply := Time.get_ticks_usec() - start
		print("sample=%d output=%d apply=%d" % [sample, output, apply])
	return true


func _measure_buses(port: RefCounted) -> bool:
	var original: Dictionary = port.capture_output()
	if not original.ok:
		return false
	for sample in 19:
		var start := Time.get_ticks_usec()
		for i in 500:
			if not port.capture_output().ok:
				return false
		var capture := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in 500:
			if not port.restore_output(original.value).ok:
				return false
		var restore := Time.get_ticks_usec() - start
		print("sample=%d capture=%d restore=%d" % [sample, capture, restore])
	return true


func _measure_restore(manager: Node) -> bool:
	var original: Dictionary = manager.capture_restore_state()
	if not original.ok:
		return false
	var plan := {"snapshot": original.value.snapshot}
	for sample in 19:
		var start := Time.get_ticks_usec()
		for i in 500:
			if not manager.apply_restore_silent(plan).ok or not manager.finalize_restore().ok:
				return false
		var apply := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in 500:
			if not manager.apply_restore_silent(plan).ok or not manager.rollback_restore_silent({}).ok:
				return false
		var rollback := Time.get_ticks_usec() - start
		print("sample=%d apply=%d rollback=%d" % [sample, apply, rollback])
	return manager.rollback_restore_silent(original.value).ok and manager.capture_restore_state().value == original.value


func _measure_cues(manager: Node) -> bool:
	var stream := AudioStreamWAV.new()
	var silence := PackedByteArray()
	silence.resize(44100)
	stream.data = silence
	stream.loop_end = silence.size()
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var ui := {"bus": &"UI"}
	var sfx := {"bus": &"SFX"}
	var spaced := OS.get_cmdline_user_args().has("--spaced")
	var count := 8 if spaced else 64
	for sample in 19:
		if spaced: await create_timer(0.05).timeout
		var start := Time.get_ticks_usec()
		for i in count:
			var result: Dictionary = manager._play_cue("ui", ui, stream)
			if not result.ok or result.value.player_slot != i % 4:
				return false
		var ui_time := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in count:
			var result: Dictionary = manager._play_cue("sfx", sfx, stream)
			if not result.ok or result.value.player_slot != i % 8:
				return false
		print("sample=%d ui=%d sfx=%d" % [sample, ui_time, Time.get_ticks_usec() - start])
	return true


func _measure_scene(manager: Node) -> bool:
	var installed := DialogicEntryManifest.scene_registration()
	if not installed.ok: return false
	var registration: Dictionary = installed.value
	var bindings: Array = registration.audio_catalogue.bindings
	var contexts: Array[Dictionary] = []
	for binding: Dictionary in bindings:
		var made := AudioManifest.make_scene_context(registration, binding.entry_id, binding.entry_id)
		if not made.ok: return false
		contexts.append(made.value)
	if contexts.is_empty(): return false
	print("entries=%d contexts=%s" % [contexts.size(), JSON.stringify(contexts).sha256_text()])
	for sample in 19:
		var start := Time.get_ticks_usec()
		for binding: Dictionary in bindings:
			var made := AudioManifest.make_scene_context(registration, binding.entry_id, binding.entry_id)
			if not made.ok: return false
		var select := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for context in contexts:
			var prepared: Dictionary = manager.prepare_scene_admission(context)
			if not prepared.ok or not manager.apply_scene_admission(prepared.value).ok:
				return false
		print("sample=%d select=%d admit=%d" % [sample, select, Time.get_ticks_usec() - start])
	return manager.get_semantic_audio_context() == contexts.back()
