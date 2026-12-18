extends SceneTree

func _initialize() -> void:
	if OS.get_environment("DWM_STARTUP_AUDIT") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	create_timer(120.0).timeout.connect(func(): quit(1))
	_measure.call_deferred()

func _measure() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var app := root.get_node("ApplicationBootstrap")
	var loader := root.get_node("StartupLoader")
	while not app.runtime_ready or loader.is_processing(): await process_frame
	var directory := DirAccess.create_temp("dwm_loads")
	if directory == null:
		quit(1)
		return
	var paths: Array[String] = []
	for index in 300:
		var path := directory.get_current_dir().path_join("%d.tres" % index)
		var resource := Resource.new()
		resource.set_meta("index", index)
		if ResourceSaver.save(resource, path) != OK:
			quit(1)
			return
		paths.append(path)
	var start := Time.get_ticks_usec()
	loader.queue_resources(paths)
	while loader.is_processing():
		loader._process(0.0)
		if Time.get_ticks_usec() - start > 30000000:
			push_error("Background load timed out")
			quit(1)
			return
		OS.delay_usec(5)
	var elapsed := Time.get_ticks_usec() - start
	for index in paths.size():
		var loaded: Resource = loader.loaded_resource(paths[index])
		if loaded == null or loaded.get_meta("index") != index:
			push_error("Unexpected background resource at %d" % index)
			quit(1)
			return
	print("BACKGROUND_LOADS ", paths.size(), " ", elapsed)
	app.request_quit()
