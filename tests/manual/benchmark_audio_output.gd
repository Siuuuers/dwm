extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("StartupLoader").set_process(false)
	var profile := preload("res://autoload/ProfileManager.gd").new()
	var manager := preload("res://autoload/AudioManager.gd").new()
	var initial := manager.initialize(profile)
	if not initial.ok:
		push_error(str(initial))
		quit(1)
		return
	var candidate: Dictionary = initial.value.duplicate(true)
	for sample in 19:
		var start := Time.get_ticks_usec()
		for i in 500:
			candidate[&"music"].volume = 0.25 if i % 2 else 0.75
			if not manager._apply_settings_output(candidate).ok:
				quit(1)
				return
		var output := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in 500:
			if not manager.apply_profile_preferences().ok:
				quit(1)
				return
		var apply := Time.get_ticks_usec() - start
		print("sample=%d output=%d apply=%d" % [sample, output, apply])
	await manager.shutdown()
	manager.free()
	profile.free()
	quit()
