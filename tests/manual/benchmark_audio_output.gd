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
	var ok := _measure_buses(port) if OS.get_cmdline_user_args().has("--buses") else _measure_settings(manager, initial.value)
	await manager.shutdown()
	manager.free()
	profile.free()
	quit(0 if ok else 1)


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
